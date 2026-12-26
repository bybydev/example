import Foundation

public protocol ProviderStreamingRuntime: Sendable {
  func stream(
    request: ProviderRequest,
    accountID: ProviderAccountID
  ) async throws -> AsyncThrowingStream<ProviderStreamEvent, Error>
}

extension ProviderRuntime: ProviderStreamingRuntime {}

func hydrateChatRuntimeAttachments(
  into messages: inout [ProviderMessage],
  loader: @Sendable (String) async -> Data?
) async throws {
  guard messages.contains(where: { !($0.attachments ?? []).isEmpty }) else { return }
  let latestUserIndex = messages.lastIndex(where: { $0.role == .user })

  for messageIndex in messages.indices {
    guard let attachments = messages[messageIndex].attachments, !attachments.isEmpty else {
      continue
    }

    var hydrated: [ChatAttachment] = []
    hydrated.reserveCapacity(attachments.count)
    var missingCurrent: [String] = []

    for var attachment in attachments {
      if !attachment.data.isEmpty {
        hydrated.append(attachment)
        continue
      }

      if let data = await loader(attachment.id), !data.isEmpty {
        attachment.data = data
        hydrated.append(attachment)
      } else if messageIndex == latestUserIndex {
        missingCurrent.append(attachment.filename)
      }
      // Missing historical blobs are omitted from the wire request. Their
      // persisted metadata remains untouched so UI can still show unavailable.
    }

    if !missingCurrent.isEmpty {
      let names = missingCurrent.joined(separator: ", ")
      throw ProviderError.invalidRequest(
        "One or more attachments for the current message are no longer available: \(names)."
      )
    }

    messages[messageIndex].attachments = hydrated.isEmpty ? nil : hydrated
  }
}

public actor ChatRuntime {
  private enum GenerationOperation: Sendable {
    case send(text: String, attachments: [ChatAttachment], userMessageID: ChatMessageID)
    case edit(messageID: ChatMessageID, text: String)
    case regenerate(confirmingUncertainCompletion: Bool)

    var telemetryName: String {
      switch self {
      case .send: "send"
      case .edit: "edit"
      case .regenerate: "regenerate"
      }
    }
  }

  private let providerRuntime: any ProviderStreamingRuntime
  private let providerWorkspace: ProviderWorkspaceStore
  private let conversations: ConversationStore
  private let toolRuntime: (any ChatConversationToolExecuting)?
  private let maxToolRounds: Int
  private let telemetry: ChatRuntimeTelemetry
  /// Attachment rows are metadata-only; bytes are fetched into the built
  /// request messages right before the provider call.
  private let attachmentByteLoader: (@Sendable (String) async -> Data?)?
  private let hasCustomAttachmentByteLoader: Bool
  private let injectCurrentDateContext: Bool
  private let currentDateProvider: @Sendable () -> Date
  private let currentTimeZoneProvider: @Sendable () -> TimeZone
  private let memoryStore: MemoryStore?
  private let memoryEnabled: Bool
  private var isWebSearchEnabledProvider: (@Sendable () async -> Bool)?

  private struct ActiveGenerationState: Sendable {
    var assistantID: ChatMessageID
    var content: String
    var reasoning: String
    var usage: ProviderUsage?
  }

  private let partialPersistenceInterval: Duration
  private var generationTasks: [ConversationID: Task<Void, Never>] = [:]
  private var activeStates: [ConversationID: ActiveGenerationState] = [:]

  public init(
    providerRuntime: any ProviderStreamingRuntime,
    providerWorkspace: ProviderWorkspaceStore,
    conversations: ConversationStore,
    toolRuntime: (any ChatConversationToolExecuting)? = nil,
    telemetryRecorder: TelemetryRecorder? = nil,
    maxToolRounds: Int = 100,
    partialPersistenceInterval: Duration = .milliseconds(300),
    attachmentByteLoader: (@Sendable (String) async -> Data?)? = nil,
    injectCurrentDateContext: Bool = false,
    currentDateProvider: @escaping @Sendable () -> Date = { .now },
    currentTimeZoneProvider: @escaping @Sendable () -> TimeZone = { .current },
    memoryStore: MemoryStore? = nil,
    memoryEnabled: Bool = false,
    isWebSearchEnabled: (@Sendable () async -> Bool)? = nil
  ) {
    self.providerRuntime = providerRuntime
    self.providerWorkspace = providerWorkspace
    self.conversations = conversations
    self.toolRuntime = toolRuntime
    self.telemetry = ChatRuntimeTelemetry(recorder: telemetryRecorder)
    self.maxToolRounds = max(1, maxToolRounds)
    self.partialPersistenceInterval = partialPersistenceInterval
    self.hasCustomAttachmentByteLoader = (attachmentByteLoader != nil)
    self.attachmentByteLoader = attachmentByteLoader
      ?? { [conversations] id in await conversations.attachmentData(id) }
    self.injectCurrentDateContext = injectCurrentDateContext
    self.currentDateProvider = currentDateProvider
    self.currentTimeZoneProvider = currentTimeZoneProvider
    self.memoryStore = memoryStore
    self.memoryEnabled = memoryEnabled
    self.isWebSearchEnabledProvider = isWebSearchEnabled
  }

  public func setWebSearchEnabled(_ enabled: Bool) {
    isWebSearchEnabledProvider = { enabled }
  }

  public func setWebSearchEnabledProvider(_ provider: (@Sendable () async -> Bool)?) {
    isWebSearchEnabledProvider = provider
  }

  public func send(
    conversationID: ConversationID,
    userText: String,
    attachments: [ChatAttachment] = [],
    userMessageID: ChatMessageID = .init()
  ) -> AsyncThrowingStream<ChatRuntimeEvent, Error> {
    start(
      conversationID: conversationID,
      operation: .send(
        text: userText,
        attachments: attachments,
        userMessageID: userMessageID
      )
    )
  }

  public func editAndResend(
    conversationID: ConversationID,
    messageID: ChatMessageID,
    newText: String
  ) -> AsyncThrowingStream<ChatRuntimeEvent, Error> {
    start(
      conversationID: conversationID,
      operation: .edit(messageID: messageID, text: newText)
    )
  }

  public func regenerate(
    conversationID: ConversationID,
    confirmingUncertainCompletion: Bool = false
  ) -> AsyncThrowingStream<ChatRuntimeEvent, Error> {
    start(
      conversationID: conversationID,
      operation: .regenerate(
        confirmingUncertainCompletion: confirmingUncertainCompletion
      )
    )
  }

  public func cancel(conversationID: ConversationID) async {
    guard let task = generationTasks[conversationID] else { return }
    task.cancel()
    await task.value
  }

  public func flushActiveGenerations() async {
    for (conversationID, state) in activeStates {
      try? await conversations.updateStreamingMessage(
        conversationID: conversationID,
        messageID: state.assistantID,
        content: state.content,
        reasoning: state.reasoning,
        usage: state.usage
      )
    }
  }

  private func start(
    conversationID: ConversationID,
    operation: GenerationOperation
  ) -> AsyncThrowingStream<ChatRuntimeEvent, Error> {
    guard generationTasks[conversationID] == nil else {
      let error = ProviderError.conversationBusy(conversationID)
      telemetry.turnFailed(
        conversationID: conversationID,
        messageID: nil,
        providerID: nil,
        accountID: nil,
        modelID: nil,
        operation: operation.telemetryName,
        error: error,
        durationMilliseconds: 0
      )
      return AsyncThrowingStream { continuation in
        continuation.finish(throwing: error)
      }
    }

    let (stream, continuation) = AsyncThrowingStream<ChatRuntimeEvent, Error>.makeStream()
    let task = Task {
      await self.runGeneration(
        conversationID: conversationID,
        operation: operation,
        continuation: continuation
      )
    }
    generationTasks[conversationID] = task
    continuation.onTermination = { @Sendable _ in task.cancel() }
    return stream
  }

  private func runGeneration(
    conversationID: ConversationID,
    operation: GenerationOperation,
    continuation: AsyncThrowingStream<ChatRuntimeEvent, Error>.Continuation
  ) async {
    defer {
      generationTasks.removeValue(forKey: conversationID)
      activeStates.removeValue(forKey: conversationID)
    }

    let turnClock = ContinuousClock()
    let turnStartedAt = turnClock.now
    let operationName = operation.telemetryName

    var assistantID: ChatMessageID?
    var telemetryProviderID: ProviderID?
    var telemetryAccountID: ProviderAccountID?
    var telemetryModelID: ModelID?
    var visibleText = ""
    var reasoningText = ""
    var visibleUsage: ProviderUsage?

    do {
      let turn = try await prepareTurn(
        conversationID: conversationID,
        operation: operation
      )
      assistantID = turn.assistantMessage.id
      telemetryProviderID = turn.assistantMessage.providerID
      telemetryAccountID = turn.assistantMessage.accountID
      telemetryModelID = turn.assistantMessage.modelID
      activeStates[conversationID] = ActiveGenerationState(
        assistantID: turn.assistantMessage.id,
        content: "",
        reasoning: "",
        usage: nil
      )
      continuation.yield(.turnStarted(turn))
      telemetry.turnStarted(turn, operation: operationName)

      let conversation = try await conversations.conversation(id: conversationID)
      let isStarterPreview = StarterPreviewTarget.isStarterAccount(conversation.accountID)
      let resolvedKind: ProviderKind
      let capabilities: ResolvedModelCapabilities
      if isStarterPreview {
        resolvedKind = .openAICompatible
        capabilities = StarterPreviewTarget.resolvedCapabilities
      } else {
        let providerState = await providerWorkspace.snapshot()
        guard let account = providerState.accounts.first(where: { $0.id == conversation.accountID }) else {
          throw ProviderError.accountNotFound(conversation.accountID)
        }
        let model = providerState.modelRecords.first {
          $0.accountID == conversation.accountID && $0.model.id == conversation.modelID
        }?.model
        resolvedKind = account.kind
        capabilities = ModelCapabilityResolver.resolve(kind: account.kind, modelID: conversation.modelID, model: model)
      }
      let contextWindowKind = capabilities.contextWindowKind
      var effectiveOptions = conversation.options
      effectiveOptions.reasoning = capabilities.reasoning.normalize(effectiveOptions.reasoning)
      if let isWebSearchEnabledProvider {
        if !isStarterPreview, await isWebSearchEnabledProvider() {
          let existingMaxUses = effectiveOptions.webSearch?.maxUses
          effectiveOptions.webSearch = WebSearchOptions(enabled: true, maxUses: existingMaxUses)
        } else {
          effectiveOptions.webSearch = nil
        }
      }
      var tools: [ChatToolDefinition]
      if !isStarterPreview, capabilities[.tools] != .unsupported, let toolRuntime {
        tools = await toolRuntime.availableTools(conversationID: conversationID)
      } else {
        tools = []
      }
      let externalTools = tools.filter { BuiltInToolID(rawValue: $0.name) == nil }
      if effectiveOptions.webSearch?.enabled == true,
        capabilities[.webSearch] == .supported,
        !ModelCapabilityResolver.allowsWebSearchWithFunctionTools(
          kind: resolvedKind,
          modelID: conversation.modelID
        ),
        externalTools.isEmpty
      {
        // Older Gemini 2.0 models reject combining google_search with function tools;
        // suppress default-on built-in client tools so explicit Web Search still works.
        tools = []
      }
      effectiveOptions.webSearch = ModelCapabilityResolver.effectiveWebSearchOptions(
        effectiveOptions.webSearch,
        kind: resolvedKind,
        modelID: conversation.modelID,
        capabilities: capabilities,
        hasActiveClientTools: !tools.isEmpty
      )

      // Computed once per turn so multi-round tool continuations preserve an identical system prefix.
      let turnDateContext: String? = injectCurrentDateContext
        ? ChatContextBuilder.currentDateContextLine(
          date: currentDateProvider(),
          timeZone: currentTimeZoneProvider()
        )
        : nil

      let turnMemoryContext: String?
      if memoryEnabled, !isStarterPreview, let memoryStore {
        let memoryState = await memoryStore.snapshot()
        turnMemoryContext = memoryState.settings.savedMemoriesEnabled
          ? MemoryStore.formatForSystemPrompt(items: memoryState.items)
          : nil
      } else {
        turnMemoryContext = nil
      }

      let attachmentBackend = AttachmentPreparation.Backend.store(
        conversations,
        byteLoaderOverride: hasCustomAttachmentByteLoader ? attachmentByteLoader : nil
      )
      let preparedConversation = try await AttachmentPreparation.prepare(
        conversation: conversation,
        kind: resolvedKind,
        capabilities: capabilities,
        backend: attachmentBackend
      )

      let context = try ChatContextBuilder.build(
        conversation: preparedConversation,
        contextWindow: capabilities.contextWindow,
        contextWindowKind: contextWindowKind,
        reservedOutputTokens: effectiveOptions.maxOutputTokens,
        modelMaxOutputTokens: capabilities.maxOutputTokens,
        tools: tools,
        capabilities: capabilities,
        providerKind: resolvedKind,
        currentDateContext: turnDateContext,
        memoryContext: turnMemoryContext
      )
      try await conversations.setContextOmissionCount(
        context.omittedMessageCount,
        conversationID: conversationID
      )
      telemetry.contextBuilt(
        context,
        conversation: conversation,
        capabilities: capabilities,
        requestIndex: 1,
        toolCount: tools.count,
        isContinuation: false,
        messageID: turn.assistantMessage.id
      )

      var requestMessages = context.messages
      // Attachment rows carry metadata only; fetch bytes for exactly the
      // messages in the built context before the first provider call.
      try await hydrateAttachments(into: &requestMessages)
      var continuationMessages: [ProviderMessage] = []
      var accumulatedUsage: ProviderUsage?
      var accumulatedWebSearches: [ChatWebSearchActivity] = []
      var toolCitations: [ChatCitation] = []
      var billingRequests: [ChatRequestBilling] = []
      var toolRoundCount = 0
      var didRequestToolWrapUp = false
      var totalToolCallCount = 0
      var webFetchCallCount = 0
      var runJSCallCount = 0
      var memoryCallCount = 0
      var pastChatSearchCallCount = 0

      while true {
        try Task.checkCancellation()
        visibleText = ""
        reasoningText = ""
        visibleUsage = accumulatedUsage
        var stepUsage: ProviderUsage?
        var response: ProviderResponse
        let requestClock = ContinuousClock()
        let requestStartedAt = requestClock.now
        var lastPersist = requestStartedAt
        var firstTokenMilliseconds: Double?
        var reasoningStartedAt: ContinuousClock.Instant?
        var reasoningEndedAt: ContinuousClock.Instant?
        let requestIndex = toolRoundCount + 1

        let request = ProviderRequest(
          model: conversation.modelID,
          messages: requestMessages,
          options: effectiveOptions,
          tools: tools,
          capabilities: capabilities,
          promptCacheKey: Self.promptCacheKey(for: conversationID)
        )
        telemetry.providerRequestStarted(
          conversation: conversation,
          messageID: turn.assistantMessage.id,
          requestIndex: requestIndex,
          requestMessageCount: request.messages.count,
          toolCount: request.tools.count
        )

        let pricingDate = Date.now
        // A tool round can resume after an account edit. Read account and
        // discovery prices together for every request, rather than reuse the
        // turn's original cached model rates.
        let pricingAccount: ProviderAccount?
        let pricing: ModelPricingSnapshot?
        if isStarterPreview {
          pricingAccount = nil
          pricing = ModelPricingSnapshot(
            source: "starter-preview",
            modelID: StarterPreviewTarget.modelID.rawValue,
            rates: ModelPricingRates(
              input: "0",
              output: "0",
              cachedInput: "0",
              cacheWrite: "0",
              longCacheWrite: "0"
            )
          )
        } else {
          let pricingState = await providerWorkspace.snapshot()
          guard let resolvedAccount = pricingState.accounts.first(where: { $0.id == conversation.accountID }) else {
            throw ProviderError.accountNotFound(conversation.accountID)
          }
          let pricingModel = pricingState.modelRecords.first {
            $0.accountID == conversation.accountID && $0.model.id == conversation.modelID
          }?.model
          pricingAccount = resolvedAccount
          pricing = ModelPriceResolver.resolve(
            account: resolvedAccount, modelID: conversation.modelID, model: pricingModel, at: pricingDate
          )
        }
        billingRequests.append(ChatBilling.requestBilling(metadata: [:], usage: nil, pricing: pricing))
        billingRequests[billingRequests.count - 1].requestedAt = pricingDate
        try await conversations.updateBillingMetadata(
          conversationID: conversationID, messageID: turn.assistantMessage.id,
          metadata: ChatBilling.metadata(existing: [:], requests: billingRequests, toolCallCount: totalToolCallCount)
        )
        var finalResponse: ProviderResponse?
        var completedStepUsage: ProviderUsage?
        do {
          let stream = try await providerRuntime.stream(
            request: request,
            accountID: conversation.accountID
          )
          for try await event in stream {
            switch event {
            case .textDelta(let value):
              try Task.checkCancellation()
              visibleText += value
              if !value.isEmpty, reasoningStartedAt != nil, reasoningEndedAt == nil {
                reasoningEndedAt = requestClock.now
              }
              continuation.yield(.textDelta(messageID: turn.assistantMessage.id, value: value))
              if firstTokenMilliseconds == nil, !value.isEmpty {
                let milliseconds = ChatRuntimeTelemetry.milliseconds(
                  requestStartedAt.duration(to: requestClock.now)
                )
                firstTokenMilliseconds = milliseconds
                telemetry.providerFirstToken(
                  conversation: conversation,
                  messageID: turn.assistantMessage.id,
                  requestIndex: requestIndex,
                  milliseconds: milliseconds
                )
              }
            case .reasoningDelta(let value):
              try Task.checkCancellation()
              reasoningText += value
              if !value.isEmpty, reasoningStartedAt == nil {
                reasoningStartedAt = requestClock.now
              }
              continuation.yield(.reasoningDelta(messageID: turn.assistantMessage.id, value: value))
              if firstTokenMilliseconds == nil, !value.isEmpty {
                let milliseconds = ChatRuntimeTelemetry.milliseconds(
                  requestStartedAt.duration(to: requestClock.now)
                )
                firstTokenMilliseconds = milliseconds
                telemetry.providerFirstToken(
                  conversation: conversation,
                  messageID: turn.assistantMessage.id,
                  requestIndex: requestIndex,
                  milliseconds: milliseconds
                )
              }
            case .webSearchActivity(let activity):
              try Task.checkCancellation()
              Self.upsertWebSearch(activity, into: &accumulatedWebSearches)
              continuation.yield(
                .webSearchActivity(messageID: turn.assistantMessage.id, value: activity)
              )
            case .usage(let value):
              try Task.checkCancellation()
              stepUsage = value
              visibleUsage = addingUsage(accumulatedUsage, value)
              if let visibleUsage {
                continuation.yield(.usage(messageID: turn.assistantMessage.id, value: visibleUsage))
              }
            case .completed(let value):
              guard finalResponse == nil else { continue }
              var completedResponse = value
              if completedResponse.text.isEmpty { completedResponse.text = visibleText }
              if completedResponse.reasoning.isEmpty { completedResponse.reasoning = reasoningText }
              if let reasoningStartedAt,
                !completedResponse.reasoning.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
              {
                let end = reasoningEndedAt ?? requestClock.now
                let duration = reasoningStartedAt.duration(to: end)
                let seconds = Double(duration.components.seconds)
                  + Double(duration.components.attoseconds) / 1e18
                completedResponse.metadata["reasoningDurationSeconds"] = String(
                  max(1, Int(seconds.rounded()))
                )
              }
              completedStepUsage = completedResponse.usage ?? stepUsage
              let completedAt = Date.now
              // A request straddling a rate boundary is only a partial estimate.
              if pricing?.coversRequest(startedAt: pricingDate, endedAt: completedAt) == false {
                completedStepUsage?.hasUnpricedCharges = true
              }
              let modelMatches: Bool
              if let pricingAccount {
                let currentAccount = try? await providerWorkspace.account(id: conversation.accountID)
                modelMatches = ModelPriceResolver.responseModelMatches(
                  account: pricingAccount, requestedModelID: conversation.modelID,
                  responseModelID: completedResponse.modelID
                )
                  && currentAccount?.hasSamePricingContext(as: pricingAccount) == true
              } else {
                modelMatches = true
              }
              billingRequests[billingRequests.count - 1] = ChatBilling.requestBilling(
                metadata: completedResponse.metadata, usage: completedStepUsage, pricing: pricing,
                modelMatches: modelMatches
              )
              billingRequests[billingRequests.count - 1].requestedAt = pricingDate
              billingRequests[billingRequests.count - 1].completedAt = completedAt
              totalToolCallCount += completedResponse.toolCalls.count
              visibleText = completedResponse.text
              reasoningText = completedResponse.reasoning
              visibleUsage = addingUsage(accumulatedUsage, completedStepUsage)
              activeStates[conversationID] = ActiveGenerationState(
                assistantID: turn.assistantMessage.id,
                content: visibleText, reasoning: reasoningText, usage: visibleUsage
              )
              // Completion is a paid receipt even when cancellation or a
              // transport error follows. Save it before either can escape.
              try await conversations.updateBillingMetadata(
                conversationID: conversationID, messageID: turn.assistantMessage.id,
                metadata: ChatBilling.metadata(existing: [:], requests: billingRequests, toolCallCount: totalToolCallCount),
                usage: visibleUsage
              )
              finalResponse = completedResponse
              for search in completedResponse.webSearches {
                Self.upsertWebSearch(search, into: &accumulatedWebSearches)
              }
              telemetry.providerRequestCompleted(
                conversation: conversation,
                messageID: turn.assistantMessage.id,
                requestIndex: requestIndex,
                response: completedResponse,
                usage: completedStepUsage,
                durationMilliseconds: ChatRuntimeTelemetry.milliseconds(
                  requestStartedAt.duration(to: requestClock.now)
                ),
                timeToFirstTokenMilliseconds: firstTokenMilliseconds
              )
            }

            activeStates[conversationID] = ActiveGenerationState(
              assistantID: turn.assistantMessage.id,
              content: visibleText,
              reasoning: reasoningText,
              usage: visibleUsage
            )
            try Task.checkCancellation()

            if lastPersist.duration(to: requestClock.now) >= partialPersistenceInterval {
              try await conversations.updateStreamingMessage(
                conversationID: conversationID,
                messageID: turn.assistantMessage.id,
                content: visibleText,
                reasoning: reasoningText,
                usage: visibleUsage
              )
              lastPersist = requestClock.now
            }
          }

          try Task.checkCancellation()
          guard let finalResponse else {
            throw ProviderError.prematureStreamEnd
          }
          response = finalResponse
        } catch {
          if finalResponse == nil {
            telemetry.providerRequestFailed(
              conversation: conversation,
              messageID: turn.assistantMessage.id,
              requestIndex: requestIndex,
              error: error,
              durationMilliseconds: ChatRuntimeTelemetry.milliseconds(
                requestStartedAt.duration(to: requestClock.now)
              ),
              timeToFirstTokenMilliseconds: firstTokenMilliseconds
            )
          }
          throw error
        }

        if !response.toolCalls.isEmpty {
          let results: [ChatToolResult]
          if toolRoundCount >= maxToolRounds {
            guard !didRequestToolWrapUp else {
              throw ProviderError.invalidRequest(
                "The model exceeded the maximum of \(maxToolRounds) consecutive tool-call rounds."
              )
            }
            didRequestToolWrapUp = true
            results = response.toolCalls.map { call in
              ChatToolResult(
                callID: call.id,
                name: call.name,
                content: .string(
                  "Tool call round limit reached for this turn (\(maxToolRounds) rounds). Do not call any more tools; answer the user now using the information already gathered, and summarize any remaining work so the user can ask to continue."
                ),
                isError: true
              )
            }
          } else {
            guard let toolRuntime else {
              throw ProviderError.invalidRequest(
                "The model requested a tool, but no tool runtime is configured."
              )
            }

            continuation.yield(
              .toolCallsStarted(
                messageID: turn.assistantMessage.id,
                value: response.toolCalls
              )
            )

            var executedResults: [ChatToolResult] = []
            executedResults.reserveCapacity(response.toolCalls.count)
            for call in response.toolCalls {
              try Task.checkCancellation()
              let result: ChatToolResult
              if call.name == BuiltInToolID.fetchURL.rawValue {
                if webFetchCallCount >= BuiltInWebFetchTool.maxCallsPerTurn {
                  result = ChatToolResult(
                    callID: call.id,
                    name: call.name,
                    content: .string(
                      "Web Fetch limit reached for this turn (\(BuiltInWebFetchTool.maxCallsPerTurn) pages). Answer using the content already fetched."
                    ),
                    isError: true
                  )
                } else {
                  webFetchCallCount += 1
                  result = await toolRuntime.execute(call, conversationID: conversationID)
                }
              } else if call.name == BuiltInToolID.runJS.rawValue {
                if runJSCallCount >= BuiltInRunJSTool.maxCallsPerTurn {
                  result = ChatToolResult(
                    callID: call.id,
                    name: call.name,
                    content: .string(
                      "JavaScript execution limit reached for this turn (\(BuiltInRunJSTool.maxCallsPerTurn) runs). Answer using the results already computed."
                    ),
                    isError: true
                  )
                } else {
                  runJSCallCount += 1
                  result = await toolRuntime.execute(call, conversationID: conversationID)
                }
              } else if call.name == BuiltInToolID.manageMemory.rawValue {
                if memoryCallCount >= BuiltInMemoryTool.maxCallsPerTurn {
                  result = ChatToolResult(
                    callID: call.id,
                    name: call.name,
                    content: .string(
                      "Memory update limit reached for this turn (\(BuiltInMemoryTool.maxCallsPerTurn) operations). Continue responding to the user."
                    ),
                    isError: true
                  )
                } else {
                  memoryCallCount += 1
                  result = await toolRuntime.execute(call, conversationID: conversationID)
                }
              } else if call.name == BuiltInToolID.searchConversations.rawValue
                || call.name == BuiltInToolID.readConversationExcerpt.rawValue
              {
                if pastChatSearchCallCount >= BuiltInConversationSearchTool.maxCallsPerTurn {
                  result = ChatToolResult(
                    callID: call.id,
                    name: call.name,
                    content: .string(
                      "Past chat search limit reached for this turn (\(BuiltInConversationSearchTool.maxCallsPerTurn) lookups). Answer using the context already retrieved."
                    ),
                    isError: true
                  )
                } else {
                  pastChatSearchCallCount += 1
                  result = await toolRuntime.execute(call, conversationID: conversationID)
                }
              } else {
                result = await toolRuntime.execute(call, conversationID: conversationID)
              }
              try Task.checkCancellation()
              if let citation = BuiltInWebFetchTool.citation(from: result),
                !toolCitations.contains(where: { $0.url == citation.url })
              {
                toolCitations.append(citation)
              }
              executedResults.append(result)
            }
            results = executedResults
          }

          let round = ChatToolRound(
            calls: response.toolCalls,
            results: results,
            assistantText: response.text,
            assistantReasoning: response.reasoning,
            usage: completedStepUsage,
            providerContinuation: response.toolContinuation
          )
          _ = try await conversations.appendToolRound(
            conversationID: conversationID,
            messageID: turn.assistantMessage.id,
            round: round
          )
          continuation.yield(.toolRound(messageID: turn.assistantMessage.id, value: round))

          accumulatedUsage = addingUsage(accumulatedUsage, completedStepUsage)
          continuationMessages.append(
            ProviderMessage(
              role: .assistant,
              content: response.text,
              reasoning: response.reasoning.isEmpty ? nil : response.reasoning,
              toolCalls: response.toolCalls,
              toolContinuation: response.toolContinuation
            )
          )
          continuationMessages.append(
            ProviderMessage(role: .tool, content: "", toolResults: results)
          )
          toolRoundCount += 1

          let continuedContext = try ChatContextBuilder.build(
            conversation: preparedConversation,
            contextWindow: capabilities.contextWindow,
            contextWindowKind: contextWindowKind,
            reservedOutputTokens: effectiveOptions.maxOutputTokens,
            modelMaxOutputTokens: capabilities.maxOutputTokens,
            tools: tools,
            requiredTailMessages: continuationMessages,
            capabilities: capabilities,
            providerKind: resolvedKind,
            currentDateContext: turnDateContext,
            memoryContext: turnMemoryContext
          )
          requestMessages = continuedContext.messages
          // Tool-round continuations rebuild context; the newest fetched bytes
          // ride along in continuationMessages, so hydrate the rebuilt tail.
          try await hydrateAttachments(into: &requestMessages)
          try await conversations.setContextOmissionCount(
            continuedContext.omittedMessageCount,
            conversationID: conversationID
          )
          telemetry.contextBuilt(
            continuedContext,
            conversation: conversation,
            capabilities: capabilities,
            requestIndex: toolRoundCount + 1,
            toolCount: tools.count,
            isContinuation: true,
            messageID: turn.assistantMessage.id
          )

          activeStates[conversationID] = ActiveGenerationState(
            assistantID: turn.assistantMessage.id,
            content: "",
            reasoning: "",
            usage: accumulatedUsage
          )
          continue
        }

        response.usage = addingUsage(accumulatedUsage, completedStepUsage)
        for index in accumulatedWebSearches.indices where accumulatedWebSearches[index].status == .searching {
          accumulatedWebSearches[index].status = .completed
        }
        response.webSearches = accumulatedWebSearches
        for citation in toolCitations where !response.citations.contains(where: { $0.url == citation.url }) {
          response.citations.append(citation)
        }
        response.metadata = ChatBilling.metadata(
          existing: response.metadata, requests: billingRequests, toolCallCount: totalToolCallCount
        )
        let completed = try await conversations.completeMessage(
          conversationID: conversationID,
          messageID: turn.assistantMessage.id,
          response: response
        )
        continuation.yield(.completed(completed))
        telemetry.turnCompleted(
          completed,
          conversationID: conversationID,
          operation: operationName,
          durationMilliseconds: ChatRuntimeTelemetry.milliseconds(
            turnStartedAt.duration(to: turnClock.now)
          ),
          webSearchEnabled: effectiveOptions.webSearch?.enabled == true,
          webFetchCount: webFetchCallCount,
          runJSCount: runJSCallCount,
          memoryCallCount: memoryCallCount,
          pastChatSearchCount: pastChatSearchCallCount
        )
        continuation.finish()
        return
      }
    } catch {
      let durationMilliseconds = ChatRuntimeTelemetry.milliseconds(
        turnStartedAt.duration(to: turnClock.now)
      )
      if Task.isCancelled || error is CancellationError {
        if let assistantID,
          let cancelled = try? await conversations.cancelMessage(
            conversationID: conversationID,
            messageID: assistantID,
            content: visibleText,
            reasoning: reasoningText
          )
        {
          continuation.yield(.cancelled(cancelled))
        }
        telemetry.turnCancelled(
          conversationID: conversationID,
          messageID: assistantID,
          providerID: telemetryProviderID,
          accountID: telemetryAccountID,
          modelID: telemetryModelID,
          operation: operationName,
          durationMilliseconds: durationMilliseconds
        )
        continuation.finish(throwing: CancellationError())
      } else {
        if let assistantID,
          let failed = try? await conversations.failMessage(
            conversationID: conversationID,
            messageID: assistantID,
            content: visibleText,
            reasoning: reasoningText,
            error: error
          )
        {
          continuation.yield(.failed(failed))
        }
        telemetry.turnFailed(
          conversationID: conversationID,
          messageID: assistantID,
          providerID: telemetryProviderID,
          accountID: telemetryAccountID,
          modelID: telemetryModelID,
          operation: operationName,
          error: error,
          durationMilliseconds: durationMilliseconds
        )
        continuation.finish(throwing: error)
      }
    }
  }

  /// Fills attachment bytes for the request messages through the blob store
  /// (just-in-time, scoped to this request). Missing historical blobs are
  /// omitted from the request; a missing attachment on the latest user turn
  /// fails that turn clearly instead of silently changing its meaning.
  private func hydrateAttachments(into messages: inout [ProviderMessage]) async throws {
    guard let attachmentByteLoader else { return }
    try await hydrateChatRuntimeAttachments(into: &messages, loader: attachmentByteLoader)
  }

  private func prepareTurn(
    conversationID: ConversationID,
    operation: GenerationOperation
  ) async throws -> ChatTurnStart {
    switch operation {
    case .send(let text, let attachments, let userMessageID):
      return try await conversations.beginTurn(
        conversationID: conversationID,
        userText: text,
        attachments: attachments,
        userMessageID: userMessageID
      )
    case .edit(let messageID, let text):
      return try await conversations.editUserMessageAndBeginTurn(
        conversationID: conversationID,
        messageID: messageID,
        newText: text
      ).turn
    case .regenerate(let confirmingUncertainCompletion):
      return try await conversations.beginRegeneration(
        conversationID: conversationID,
        confirmingUncertainCompletion: confirmingUncertainCompletion
      ).turn
    }
  }

  private func addingUsage(_ lhs: ProviderUsage?, _ rhs: ProviderUsage?) -> ProviderUsage? {
    guard lhs != nil || rhs != nil else { return nil }
    return ProviderUsage(
      inputTokens: adding(lhs?.inputTokens, rhs?.inputTokens),
      outputTokens: adding(lhs?.outputTokens, rhs?.outputTokens),
      cachedInputTokens: adding(lhs?.cachedInputTokens, rhs?.cachedInputTokens),
      reasoningTokens: adding(lhs?.reasoningTokens, rhs?.reasoningTokens),
      cacheWriteTokens: adding(lhs?.cacheWriteTokens, rhs?.cacheWriteTokens),
      longCacheWriteTokens: adding(lhs?.longCacheWriteTokens, rhs?.longCacheWriteTokens),
      hasUnpricedCharges: lhs?.hasUnpricedCharges == true || rhs?.hasUnpricedCharges == true
        ? true : (lhs?.hasUnpricedCharges ?? rhs?.hasUnpricedCharges),
      webSearchCount: adding(lhs?.webSearchCount, rhs?.webSearchCount)
    )
  }

  private static func upsertWebSearch(
    _ activity: ChatWebSearchActivity,
    into searches: inout [ChatWebSearchActivity]
  ) {
    if let index = searches.firstIndex(where: { $0.id == activity.id }) {
      searches[index] = searches[index].merging(activity)
    } else {
      searches.append(activity)
    }
  }

  private func adding(_ lhs: Int?, _ rhs: Int?) -> Int? {
    guard lhs != nil || rhs != nil else { return nil }
    return (lhs ?? 0) + (rhs ?? 0)
  }

  static func promptCacheKey(for conversationID: ConversationID) -> String {
    let raw = conversationID.rawValue.trimmingCharacters(in: .whitespacesAndNewlines)
    let prefixed = "byokchat:\(raw)"
    if prefixed.count <= 64, prefixed.unicodeScalars.allSatisfy({ $0.value < 0x80 }) {
      return prefixed
    }
    var hash: UInt64 = 14_695_981_039_346_656_037
    for byte in raw.utf8 {
      hash ^= UInt64(byte)
      hash &*= 1_099_511_628_211
    }
    return "byokchat:\(String(hash, radix: 16, uppercase: false))"
  }
}
