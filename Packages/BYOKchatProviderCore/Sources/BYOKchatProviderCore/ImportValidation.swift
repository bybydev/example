import Foundation

public struct SanitizedImportResult<State: Sendable>: Sendable {
  public var state: State
  public var warnings: [String]

  public init(state: State, warnings: [String] = []) {
    self.state = state
    self.warnings = warnings
  }
}

public enum WorkspaceImportValidator {
  private struct AccountModelKey: Hashable {
    var accountID: ProviderAccountID
    var modelID: ModelID
  }

  private static func validateCapabilityEvidence(_ model: ProviderModel) throws {
    func invalid(_ message: String) -> ProviderError {
      .importConflict("Model \(model.id.rawValue): \(message)")
    }
    if let value = model.contextWindow, value <= 0 { throw invalid("context window must be positive.") }
    if let value = model.maxOutputTokens, value <= 0 { throw invalid("maximum output tokens must be positive.") }
    guard let control = model.capabilityEvidence?.reasoningControl else { return }
    guard Set(control.efforts).count == control.efforts.count else { throw invalid("duplicate reasoning efforts.") }
    if control.kind == .efforts, control.efforts.isEmpty { throw invalid("effort controls must contain valid choices.") }
    if let value = control.defaultEffort, control.kind == .efforts, !control.efforts.contains(value) {
      throw invalid("default effort is not in the supported choices.")
    }
    if control.allowsOff, control.offWireValue == nil { throw invalid("Off requires an explicit wire representation.") }
    if control.kind == .budget, control.budget == nil { throw invalid("budget control is missing its bounds.") }
    if control.combinesEffortAndBudget == true, control.budget == nil || control.efforts.isEmpty {
      throw invalid("combined controls require both an effort list and a budget.")
    }
    if let support = model.capabilityEvidence?.facts[.reasoning]?.support,
      (support == .unsupported && control.kind != .unsupported && control.kind != .unknown)
        || (support == .supported && control.kind == .unsupported) {
      throw invalid("reasoning support contradicts the control metadata.")
    }
    if let budget = control.budget {
      guard budget.minimum > 0, budget.maximum.map({ $0 >= budget.minimum }) ?? true,
        (budget.defaultTokens == -1 && budget.allowsAutomatic)
          || (budget.defaultTokens >= budget.minimum && budget.defaultTokens <= (budget.maximum ?? Int.max))
      else { throw invalid("invalid thinking budget bounds or default.") }
    }
  }

  public static func validateProviderWorkspace(_ workspace: ProviderWorkspaceState) throws {
    try requireUnique(
      workspace.customProviders,
      id: \ProviderDefinition.id,
      description: { "Duplicate custom provider ID: \($0.rawValue)" }
    )
    try requireUnique(
      workspace.accounts,
      id: \ProviderAccount.id,
      description: { "Duplicate provider account ID: \($0.rawValue)" }
    )
    try requireUnique(
      workspace.modelRecords,
      id: { AccountModelKey(accountID: $0.accountID, modelID: $0.model.id) },
      description: {
        "Duplicate model record for account \($0.accountID.rawValue) and model \($0.modelID.rawValue)."
      }
    )

    let builtInDefinitions = BuiltInProviders.all
    let builtInByID = Dictionary(uniqueKeysWithValues: builtInDefinitions.map { ($0.id, $0) })

    for definition in workspace.customProviders {
      guard !definition.isBuiltIn else {
        throw ProviderError.importConflict(
          "Imported custom provider \(definition.id.rawValue) is incorrectly marked as built in."
        )
      }
      // A workspace created before a provider became first-class can still
      // contain a custom definition with the same stable ID (for example
      // `xai`). Account.kind is authoritative in schema v2, so retaining that
      // legacy definition is safe as long as it never replaces the built-in
      // registry entry. New collisions remain blocked by upsertCustomProvider.
      do {
        try ProviderRegistry.validate(definition)
      } catch {
        throw ProviderError.importConflict(
          "Custom provider \(definition.id.rawValue) is invalid: \(error.localizedDescription)"
        )
      }
      try requireUnique(
        definition.seedModels,
        id: \ProviderModel.id,
        description: {
          "Custom provider \(definition.id.rawValue) contains duplicate seed model \($0.rawValue)."
        }
      )
      for model in definition.seedModels { try validateCapabilityEvidence(model) }
      for model in definition.seedModels where model.providerID != definition.id {
        throw ProviderError.importConflict(
          "Seed model \(model.id.rawValue) does not belong to provider \(definition.id.rawValue)."
        )
      }
    }

    let accountsByID = Dictionary(uniqueKeysWithValues: workspace.accounts.map { ($0.id, $0) })
    for account in workspace.accounts {
      guard !account.label.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else {
        throw ProviderError.importConflict(
          "Provider account \(account.id.rawValue) has an empty label."
        )
      }

      let definition: ProviderDefinition
      if account.kind == .openAICompatible {
        guard account.baseURLOverride != nil else {
          throw ProviderError.importConflict(
            "Custom provider account \(account.label) is missing its endpoint."
          )
        }
        definition = account.definition
      } else {
        guard let expectedProviderID = account.kind.defaultProviderID,
          expectedProviderID == account.providerID,
          let builtIn = builtInByID[expectedProviderID]
        else {
          throw ProviderError.importConflict(
            "Account \(account.label) does not match its built-in provider kind."
          )
        }
        definition = builtIn
      }

      if let baseURL = account.baseURLOverride {
        do {
          try ProviderHTTP.validateBaseURL(
            baseURL,
            allowsLocalHTTP: definition.allowsLocalHTTP
              || account.kind == .openAICompatible && isPrivateNetworkURL(baseURL)
          )
        } catch {
          throw ProviderError.importConflict(
            "Account \(account.label) contains an invalid endpoint override."
          )
        }
      }
      if let unsafe = account.additionalHeaders.keys.first(where: ProviderHTTP.isForbiddenCustomHeader) {
        throw ProviderError.importConflict(
          "Account \(account.label) contains forbidden header \(unsafe)."
        )
      }

      if account.kind == .openAICompatible,
        let auth = account.authChoice,
        case .header(let name) = auth,
        ProviderHTTP.isForbiddenCustomHeader(name)
      {
        throw ProviderError.importConflict(
          "Account \(account.label) uses a forbidden authentication header \(name)."
        )
      }
    }

    for record in workspace.modelRecords {
      try validateCapabilityEvidence(record.model)
      guard let account = accountsByID[record.accountID] else {
        throw ProviderError.importConflict(
          "Model \(record.model.id.rawValue) references unknown account \(record.accountID.rawValue)."
        )
      }
      guard record.model.providerID == account.providerID else {
        throw ProviderError.importConflict(
          "Model \(record.model.id.rawValue) does not match account \(account.label)'s provider."
        )
      }
    }

    if let defaultAccountID = workspace.defaultAccountID,
      accountsByID[defaultAccountID] == nil
    {
      throw ProviderError.importConflict(
        "The default provider account \(defaultAccountID.rawValue) does not exist."
      )
    }

    for (providerValue, accountValue) in workspace.providerDefaultAccountIDs {
      let accountID = ProviderAccountID(rawValue: accountValue)
      guard let account = accountsByID[accountID] else {
        throw ProviderError.importConflict(
          "A provider-specific default references unknown account \(accountValue)."
        )
      }
      guard account.providerID.rawValue == providerValue else {
        throw ProviderError.importConflict(
          "Default account \(accountValue) belongs to a different provider than \(providerValue)."
        )
      }
    }
  }

  public static func validateConversationWorkspace(
    _ workspace: ConversationWorkspaceState,
    allowMetadataOnlyAttachments: Bool = false
  ) throws {
    try requireUnique(
      workspace.conversations,
      id: \ChatConversation.id,
      description: { "Duplicate conversation ID: \($0.rawValue)" }
    )

    var messageIDs: Set<ChatMessageID> = []
    for conversation in workspace.conversations {
      for message in conversation.messages {
        guard messageIDs.insert(message.id).inserted else {
          throw ProviderError.importConflict(
            "Duplicate chat message ID: \(message.id.rawValue)"
          )
        }
        try validateAttachments(
          message.attachments ?? [],
          messageID: message.id,
          allowMetadataOnly: allowMetadataOnlyAttachments
        )
        try validateProviderContinuation(message.providerContinuation, messageID: message.id)
        let toolRounds = message.toolRounds ?? []
        if message.role == .user, !toolRounds.isEmpty {
          throw ProviderError.importConflict(
            "User message \(message.id.rawValue) cannot contain assistant tool-call rounds."
          )
        }
        try validateToolRounds(toolRounds, messageID: message.id)
      }
    }
  }

  public static func validateConversationTargets(
    _ conversations: [ChatConversation],
    accounts: [ProviderAccount],
    allowMissingAccounts: Bool = false
  ) throws {
    try requireUnique(
      accounts,
      id: \ProviderAccount.id,
      description: { "Duplicate provider account ID: \($0.rawValue)" }
    )
    let accountsByID = Dictionary(uniqueKeysWithValues: accounts.map { ($0.id, $0) })
    for conversation in conversations {
      guard let account = accountsByID[conversation.accountID] else {
        if allowMissingAccounts {
          continue
        }
        throw ProviderError.importConflict(
          "Conversation \(conversation.title) references unknown provider account \(conversation.accountID.rawValue)."
        )
      }
      guard account.providerID == conversation.providerID else {
        throw ProviderError.importConflict(
          "Conversation \(conversation.title) does not match its provider account."
        )
      }
    }
  }

  public static func sanitizeProviderWorkspace(
    _ workspace: ProviderWorkspaceState
  ) -> SanitizedImportResult<ProviderWorkspaceState> {
    var result = workspace
    let builtInByID = Dictionary(uniqueKeysWithValues: BuiltInProviders.all.map { ($0.id, $0) })

    var skippedCustomProviders = 0
    var skippedAccounts = 0
    var droppedOrphanModels = 0
    var repairedModelCapabilities = 0
    var repairedDefaults = 0
    var strippedAccountHeaders = 0

    func sanitizedModel(_ model: ProviderModel) -> ProviderModel {
      var value = model
      var repaired = false
      if let cw = value.contextWindow, cw <= 0 {
        value.contextWindow = nil
        repaired = true
      }
      if let maxOut = value.maxOutputTokens, maxOut <= 0 {
        value.maxOutputTokens = nil
        repaired = true
      }
      if value.capabilityEvidence != nil {
        do {
          try validateCapabilityEvidence(value)
        } catch {
          value.capabilityEvidence = nil
          repaired = true
        }
      }
      if repaired {
        repairedModelCapabilities += 1
      }
      return value
    }

    var seenCustomProviderIDs: Set<ProviderID> = []
    var cleanCustomProviders: [ProviderDefinition] = []
    for var definition in workspace.customProviders {
      guard seenCustomProviderIDs.insert(definition.id).inserted else {
        skippedCustomProviders += 1
        continue
      }
      guard !definition.isBuiltIn else {
        skippedCustomProviders += 1
        continue
      }
      do {
        try ProviderRegistry.validate(definition)
      } catch {
        skippedCustomProviders += 1
        continue
      }

      var seenSeedIDs: Set<ModelID> = []
      var cleanSeeds: [ProviderModel] = []
      for model in definition.seedModels {
        guard model.providerID == definition.id,
          seenSeedIDs.insert(model.id).inserted
        else {
          droppedOrphanModels += 1
          continue
        }
        cleanSeeds.append(sanitizedModel(model))
      }
      definition.seedModels = cleanSeeds
      cleanCustomProviders.append(definition)
    }
    result.customProviders = cleanCustomProviders

    var seenAccountIDs: Set<ProviderAccountID> = []
    var cleanAccounts: [ProviderAccount] = []
    for var account in workspace.accounts {
      guard seenAccountIDs.insert(account.id).inserted else {
        skippedAccounts += 1
        continue
      }
      guard !account.label.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else {
        skippedAccounts += 1
        continue
      }

      let definition: ProviderDefinition
      if account.kind == .openAICompatible {
        guard account.baseURLOverride != nil else {
          skippedAccounts += 1
          continue
        }
        definition = account.definition
      } else {
        guard let expectedProviderID = account.kind.defaultProviderID,
          expectedProviderID == account.providerID,
          let builtIn = builtInByID[expectedProviderID]
        else {
          skippedAccounts += 1
          continue
        }
        definition = builtIn
      }

      if let baseURL = account.baseURLOverride {
        do {
          try ProviderHTTP.validateBaseURL(
            baseURL,
            allowsLocalHTTP: definition.allowsLocalHTTP
              || (account.kind == .openAICompatible && isPrivateNetworkURL(baseURL))
          )
        } catch {
          skippedAccounts += 1
          continue
        }
      }

      if account.kind == .openAICompatible,
        let auth = account.authChoice,
        case .header(let name) = auth,
        ProviderHTTP.isForbiddenCustomHeader(name)
      {
        skippedAccounts += 1
        continue
      }

      let filteredHeaders = account.additionalHeaders.filter {
        !ProviderHTTP.isForbiddenCustomHeader($0.key)
      }
      if filteredHeaders.count != account.additionalHeaders.count {
        strippedAccountHeaders += account.additionalHeaders.count - filteredHeaders.count
        account.additionalHeaders = filteredHeaders
      }

      cleanAccounts.append(account)
    }
    result.accounts = cleanAccounts

    let validAccountsByID = Dictionary(uniqueKeysWithValues: cleanAccounts.map { ($0.id, $0) })

    var seenModelKeys: Set<AccountModelKey> = []
    var cleanModelRecords: [AccountModelRecord] = []
    for var record in workspace.modelRecords {
      let key = AccountModelKey(accountID: record.accountID, modelID: record.model.id)
      guard seenModelKeys.insert(key).inserted else {
        droppedOrphanModels += 1
        continue
      }
      guard let account = validAccountsByID[record.accountID],
        record.model.providerID == account.providerID
      else {
        droppedOrphanModels += 1
        continue
      }
      record.model = sanitizedModel(record.model)
      cleanModelRecords.append(record)
    }
    result.modelRecords = cleanModelRecords

    if let defaultAccountID = result.defaultAccountID,
      validAccountsByID[defaultAccountID] == nil
    {
      result.defaultAccountID = nil
      repairedDefaults += 1
    }

    var cleanProviderDefaults: [String: String] = [:]
    for (providerValue, accountValue) in result.providerDefaultAccountIDs {
      let accountID = ProviderAccountID(rawValue: accountValue)
      if let account = validAccountsByID[accountID], account.providerID.rawValue == providerValue {
        cleanProviderDefaults[providerValue] = accountValue
      } else {
        repairedDefaults += 1
      }
    }
    result.providerDefaultAccountIDs = cleanProviderDefaults

    var warnings: [String] = []
    if skippedCustomProviders > 0 {
      warnings.append(
        "\(skippedCustomProviders) invalid custom \(skippedCustomProviders == 1 ? "provider was" : "providers were") skipped."
      )
    }
    if skippedAccounts > 0 {
      warnings.append(
        "\(skippedAccounts) invalid \(skippedAccounts == 1 ? "connection was" : "connections were") skipped."
      )
    }
    if strippedAccountHeaders > 0 {
      warnings.append(
        "\(strippedAccountHeaders) unsupported connection \(strippedAccountHeaders == 1 ? "header was" : "headers were") removed."
      )
    }
    if droppedOrphanModels > 0 {
      warnings.append(
        "\(droppedOrphanModels) orphaned model \(droppedOrphanModels == 1 ? "record was" : "records were") removed."
      )
    }
    if repairedModelCapabilities > 0 {
      warnings.append(
        "\(repairedModelCapabilities) model capability \(repairedModelCapabilities == 1 ? "entry was" : "entries were") repaired."
      )
    }
    if repairedDefaults > 0 {
      warnings.append(
        "\(repairedDefaults) stale default connection \(repairedDefaults == 1 ? "reference was" : "references were") cleared."
      )
    }
    return SanitizedImportResult(state: result, warnings: warnings)
  }

  public static func sanitizeConversationWorkspace(
    _ workspace: ConversationWorkspaceState,
    allowMetadataOnlyAttachments: Bool = false
  ) -> SanitizedImportResult<ConversationWorkspaceState> {
    var result = workspace
    var seenConversationIDs: Set<ConversationID> = []
    var seenMessageIDs: Set<ChatMessageID> = []

    var skippedDuplicateConversations = 0
    var deduplicatedMessageIDs = 0
    var droppedAttachments = 0
    var repairedEmptyMessages = 0
    var droppedToolRounds = 0
    var droppedContinuations = 0

    func sanitizedContinuation(_ continuation: ProviderToolContinuation?) -> ProviderToolContinuation? {
      guard let continuation else { return nil }
      let byteCount = continuation.payload.compactJSONString().utf8.count
      guard byteCount <= 1_024 * 1_024 else {
        droppedContinuations += 1
        return nil
      }
      return continuation
    }

    func sanitizedToolRounds(_ rounds: [ChatToolRound]) -> [ChatToolRound] {
      var seenRoundIDs: Set<String> = []
      var cleanRounds: [ChatToolRound] = []
      for var round in rounds {
        guard cleanRounds.count < 256 else {
          droppedToolRounds += 1
          continue
        }
        guard seenRoundIDs.insert(round.id).inserted else {
          droppedToolRounds += 1
          continue
        }
        guard !round.calls.isEmpty, round.calls.count <= 32 else {
          droppedToolRounds += 1
          continue
        }
        var seenCallIDs: Set<String> = []
        var callsByID: [String: ChatToolCall] = [:]
        var callsValid = true
        for call in round.calls {
          guard !call.id.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty,
            !call.name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty,
            seenCallIDs.insert(call.id).inserted
          else {
            callsValid = false
            break
          }
          callsByID[call.id] = call
        }
        guard callsValid else {
          droppedToolRounds += 1
          continue
        }

        var seenResultIDs: Set<String> = []
        var resultsValid = true
        for resultItem in round.results {
          guard !resultItem.name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty,
            seenResultIDs.insert(resultItem.callID).inserted,
            callsByID[resultItem.callID]?.name == resultItem.name
          else {
            resultsValid = false
            break
          }
        }
        guard resultsValid, seenResultIDs == seenCallIDs else {
          droppedToolRounds += 1
          continue
        }

        round.providerContinuation = sanitizedContinuation(round.providerContinuation)
        cleanRounds.append(round)
      }
      return cleanRounds
    }

    var cleanConversations: [ChatConversation] = []
    cleanConversations.reserveCapacity(workspace.conversations.count)

    for var conversation in workspace.conversations {
      guard seenConversationIDs.insert(conversation.id).inserted else {
        skippedDuplicateConversations += 1
        continue
      }

      for msgIndex in conversation.messages.indices {
        var message = conversation.messages[msgIndex]
        if !seenMessageIDs.insert(message.id).inserted {
          message.id = ChatMessageID()
          seenMessageIDs.insert(message.id)
          deduplicatedMessageIDs += 1
        }

        if let attachments = message.attachments, !attachments.isEmpty {
          var seenAttachmentIDs: Set<String> = []
          var keptAttachments: [ChatAttachment] = []
          var totalBytes = 0
          for var attachment in attachments {
            guard keptAttachments.count < 8 else {
              droppedAttachments += 1
              continue
            }
            guard seenAttachmentIDs.insert(attachment.id).inserted else {
              droppedAttachments += 1
              continue
            }
            let hasBytes = allowMetadataOnlyAttachments
              ? attachment.byteCount > 0
              : !attachment.data.isEmpty
            guard hasBytes,
              attachment.byteCount <= 20 * 1_024 * 1_024,
              totalBytes + attachment.byteCount <= 40 * 1_024 * 1_024
            else {
              droppedAttachments += 1
              continue
            }
            if attachment.filename.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
              attachment.filename = "file"
            }
            if attachment.mimeType.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
              attachment.mimeType = "application/octet-stream"
            }
            totalBytes += attachment.byteCount
            keptAttachments.append(attachment)
          }
          message.attachments = keptAttachments.isEmpty ? nil : keptAttachments
        }

        message.providerContinuation = sanitizedContinuation(message.providerContinuation)

        if let rounds = message.toolRounds, !rounds.isEmpty {
          if message.role == .user {
            droppedToolRounds += rounds.count
            message.toolRounds = nil
          } else {
            let cleanRounds = sanitizedToolRounds(rounds)
            message.toolRounds = cleanRounds.isEmpty ? nil : cleanRounds
          }
        }

        if message.role == .user,
          message.content.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty,
          (message.attachments ?? []).isEmpty
        {
          message.content = ConversationStore.missingAttachmentFallbackContent
          repairedEmptyMessages += 1
        }

        conversation.messages[msgIndex] = message
      }

      cleanConversations.append(conversation)
    }

    result.conversations = cleanConversations

    var warnings: [String] = []
    if skippedDuplicateConversations > 0 {
      warnings.append(
        "\(skippedDuplicateConversations) duplicate \(skippedDuplicateConversations == 1 ? "chat was" : "chats were") skipped."
      )
    }
    if deduplicatedMessageIDs > 0 {
      warnings.append(
        "\(deduplicatedMessageIDs) duplicate message \(deduplicatedMessageIDs == 1 ? "ID was" : "IDs were") repaired."
      )
    }
    if droppedAttachments > 0 {
      warnings.append(
        "\(droppedAttachments) invalid or oversized \(droppedAttachments == 1 ? "attachment was" : "attachments were") omitted."
      )
    }
    if repairedEmptyMessages > 0 {
      warnings.append(
        "\(repairedEmptyMessages) empty user \(repairedEmptyMessages == 1 ? "message was" : "messages were") repaired with placeholder text."
      )
    }
    if droppedToolRounds > 0 {
      warnings.append(
        "\(droppedToolRounds) invalid tool-call \(droppedToolRounds == 1 ? "round was" : "rounds were") omitted."
      )
    }
    if droppedContinuations > 0 {
      warnings.append(
        "\(droppedContinuations) oversized continuation \(droppedContinuations == 1 ? "payload was" : "payloads were") cleared."
      )
    }
    return SanitizedImportResult(state: result, warnings: warnings)
  }

  private static func validateAttachments(
    _ attachments: [ChatAttachment],
    messageID: ChatMessageID,
    allowMetadataOnly: Bool = false
  ) throws {
    guard attachments.count <= 8 else {
      throw ProviderError.importConflict(
        "Message \(messageID.rawValue) contains more than 8 attachments."
      )
    }
    guard attachments.allSatisfy({ attachment in
      let hasBytes = allowMetadataOnly ? attachment.byteCount > 0 : !attachment.data.isEmpty
      return hasBytes && attachment.byteCount <= 20 * 1_024 * 1_024
    }) else {
      throw ProviderError.importConflict(
        "Message \(messageID.rawValue) contains an empty attachment or one larger than 20 MB."
      )
    }
    guard attachments.reduce(0, { $0 + $1.byteCount }) <= 40 * 1_024 * 1_024 else {
      throw ProviderError.importConflict(
        "Message \(messageID.rawValue) contains more than 40 MB of attachments."
      )
    }
    try requireUnique(
      attachments,
      id: \ChatAttachment.id,
      description: { "Message \(messageID.rawValue) contains duplicate attachment ID: \($0)" }
    )
    for attachment in attachments {
      guard !attachment.filename.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else {
        throw ProviderError.importConflict(
          "Message \(messageID.rawValue) contains an attachment with an empty filename."
        )
      }
      guard !attachment.mimeType.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else {
        throw ProviderError.importConflict(
          "Message \(messageID.rawValue) contains an attachment with an empty MIME type."
        )
      }
    }
  }

  private static func validateToolRounds(
    _ rounds: [ChatToolRound],
    messageID: ChatMessageID
  ) throws {
    guard rounds.count <= 256 else {
      throw ProviderError.importConflict(
        "Message \(messageID.rawValue) contains more than 256 tool-call rounds."
      )
    }
    try requireUnique(
      rounds,
      id: \ChatToolRound.id,
      description: { "Message \(messageID.rawValue) contains duplicate tool round ID: \($0)" }
    )

    for round in rounds {
      guard !round.calls.isEmpty, round.calls.count <= 32 else {
        throw ProviderError.importConflict(
          "Message \(messageID.rawValue) contains an invalid tool-call round."
        )
      }
      try requireUnique(
        round.calls,
        id: \ChatToolCall.id,
        description: { "Message \(messageID.rawValue) contains duplicate tool call ID: \($0)" }
      )
      try requireUnique(
        round.results,
        id: \ChatToolResult.callID,
        description: { "Message \(messageID.rawValue) contains duplicate tool result ID: \($0)" }
      )

      let callsByID = Dictionary(uniqueKeysWithValues: round.calls.map { ($0.id, $0) })
      guard Set(callsByID.keys) == Set(round.results.map(\.callID)) else {
        throw ProviderError.importConflict(
          "Message \(messageID.rawValue) contains tool results that do not match its tool calls."
        )
      }

      for call in round.calls {
        guard !call.id.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty,
          !call.name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
        else {
          throw ProviderError.importConflict(
            "Message \(messageID.rawValue) contains a tool call with an empty ID or name."
          )
        }
      }
      for result in round.results {
        guard !result.name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty,
          callsByID[result.callID]?.name == result.name
        else {
          throw ProviderError.importConflict(
            "Message \(messageID.rawValue) contains a tool result with invalid call metadata."
          )
        }
      }

      try validateProviderContinuation(round.providerContinuation, messageID: messageID)
    }
  }

  private static func validateProviderContinuation(
    _ continuation: ProviderToolContinuation?,
    messageID: ChatMessageID
  ) throws {
    guard let continuation else { return }
    let byteCount = continuation.payload.compactJSONString().utf8.count
    guard byteCount <= 1_024 * 1_024 else {
      throw ProviderError.importConflict(
        "Message \(messageID.rawValue) contains oversized provider continuation metadata."
      )
    }
  }

  private static func isPrivateNetworkURL(_ url: URL) -> Bool {
    guard url.scheme?.lowercased() == "http", let host = url.host else { return false }
    return ProviderHTTP.isPrivateNetworkHost(host)
  }

  private static func requireUnique<Value, ID: Hashable>(
    _ values: [Value],
    id: (Value) -> ID,
    description: (ID) -> String
  ) throws {
    var seen: Set<ID> = []
    for value in values {
      let identifier = id(value)
      guard seen.insert(identifier).inserted else {
        throw ProviderError.importConflict(description(identifier))
      }
    }
  }
}
