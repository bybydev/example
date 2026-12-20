import Foundation

#if canImport(FoundationNetworking)
  import FoundationNetworking
#endif

public protocol ProviderAdapter: Sendable {
  var providerID: ProviderID { get }
  func testConnection(account: ResolvedProviderAccount, model: ModelID) async throws
  func listModels(account: ResolvedProviderAccount) async throws -> [ProviderModel]
  func generate(request: ProviderRequest, account: ResolvedProviderAccount) async throws
    -> ProviderResponse
  func stream(request: ProviderRequest, account: ResolvedProviderAccount) -> AsyncThrowingStream<
    ProviderStreamEvent, Error
  >
}

public struct OpenAICompatibleAdapter: ProviderAdapter, Sendable {
  public let definition: ProviderDefinition
  public let transport: any ProviderHTTPTransport
  public var providerID: ProviderID { definition.id }

  public init(
    definition: ProviderDefinition,
    transport: any ProviderHTTPTransport = URLSessionProviderHTTPTransport()
  ) {
    self.definition = definition
    self.transport = transport
  }

  public func testConnection(account: ResolvedProviderAccount, model: ModelID) async throws {
    let control = ModelCapabilityResolver.reasoningControl(
      kind: definition.capabilityKind, modelID: model
    )
    let probeReasoning: ReasoningOptions?
    let probeMaxTokens: Int
    if control.allowsOff {
      probeReasoning = .init(enabled: false)
      probeMaxTokens = 16
    } else if control.kind == .efforts, let lowest = control.efforts.first {
      probeReasoning = .init(enabled: true, effort: lowest)
      probeMaxTokens = 1_024
    } else if control.kind == .unsupported {
      probeReasoning = nil
      probeMaxTokens = 16
    } else {
      // Fixed-reasoning or unknown models (including Ollama/LM Studio and
      // newly discovered cloud models) may think by default.
      probeReasoning = nil
      probeMaxTokens = 1_024
    }

    _ = try await generate(
      request: .init(
        model: model,
        messages: [.init(role: .user, content: "Return exactly OK.")],
        options: .init(maxOutputTokens: probeMaxTokens, reasoning: probeReasoning)
      ),
      account: account
    )
  }

  public func listModels(account: ResolvedProviderAccount) async throws -> [ProviderModel] {
    guard let path = definition.modelsPath else { return definition.seedModels }
    let baseURL = account.kind.normalizedBaseURL(
      account.baseURLOverride ?? definition.defaultBaseURL)
    let url = try ProviderHTTP.endpoint(
      baseURL: baseURL,
      path: path,
      allowsLocalHTTP: definition.allowsLocalHTTP
    )
    let request = try makeRequest(
      url: url, method: "GET", account: account, acceptsEventStream: false)
    let response = try await transport.data(for: request)
    try validate(response)
    let decoded: ModelsResponse
    do {
      decoded = try JSONDecoder.provider.decode(ModelsResponse.self, from: response.data)
    } catch {
      throw ProviderError.invalidResponse
    }
    let discovered = decoded.data.compactMap(discoveredModel(from:))
    return mergeModels(seed: definition.seedModels, discovered: discovered)
  }

  private func discoveredModel(from wire: ModelWire) -> ProviderModel? {
    if definition.behavior == .openRouter, !Self.isOpenRouterInteractiveChatModel(wire) {
      return nil
    }
    if definition.behavior == .vercelAI, !Self.isVercelInteractiveChatModel(wire) {
      return nil
    }
    if definition.behavior == .mistral,
      wire.archived == true || wire.capabilities?.completionChat == false
    {
      return nil
    }
    if definition.behavior == .meta, !Self.isLikelyMetaChatModel(id: wire.id) {
      return nil
    }
    if definition.behavior == .nvidia, !Self.isLikelyNVIDIAChatModel(id: wire.id) {
      return nil
    }
    if definition.behavior == .groq,
      wire.active == false || !Self.isLikelyGroqChatModel(id: wire.id)
    {
      return nil
    }
    if definition.behavior == .together {
      if let type = wire.type?.trimmingCharacters(in: .whitespacesAndNewlines).lowercased(),
        !type.isEmpty
      {
        guard type == "chat" else { return nil }
      } else if !Self.isLikelyTogetherChatModel(id: wire.id) {
        return nil
      }
    }
    if definition.behavior == .fireworks {
      if let supportsChat = wire.supportsChat {
        guard supportsChat else { return nil }
      } else if !Self.isLikelyFireworksChatModel(id: wire.id) {
        return nil
      }
    }
    var evidence = ModelCapabilityEvidence()
    // OpenRouter and DeepSeek supply exhaustive modality lists when present.
    // Custom-compatible catalogs may provide partial hints using the same field names.
    let rawInputModalities = wire.architecture?.inputModalities ?? wire.inputModalities
    let rawOutputModalities = wire.architecture?.outputModalities ?? wire.outputModalities
    let exhaustiveModalities = definition.behavior == .openRouter || definition.behavior == .deepSeek
    let exhaustiveParameters = definition.behavior == .openRouter
    evidence.modalities(rawInputModalities, input: true, exhaustive: exhaustiveModalities)
    evidence.modalities(rawOutputModalities, input: false, exhaustive: exhaustiveModalities)
    evidence.parameters(wire.supportedParameters, exhaustive: exhaustiveParameters)
    var supportedParameters = Set(wire.supportedParameters ?? [])
    var inputModalities = Set(rawInputModalities ?? ["text"])
    if let capabilities = wire.capabilities {
      if let functionCalling = capabilities.functionCalling {
        evidence.set(.tools, supported: functionCalling, source: .discovery)
        if functionCalling { supportedParameters.insert("tools") }
      }
      if let vision = capabilities.vision {
        evidence.set(.imageInput, supported: vision, source: .discovery)
        if vision { inputModalities.insert("image") }
      }
    }
    if let supportsTools = wire.supportsTools {
      evidence.set(.tools, supported: supportsTools, source: .discovery)
      if supportsTools { supportedParameters.insert("tools") }
    }
    if let supportsImageInput = wire.supportsImageInput {
      evidence.set(.imageInput, supported: supportsImageInput, source: .discovery)
      if supportsImageInput { inputModalities.insert("image") }
    }
    if definition.behavior == .vercelAI, let rawTags = wire.tags {
      let tags = Set(rawTags.map { $0.trimmingCharacters(in: .whitespacesAndNewlines).lowercased() })
      if tags.contains("vision") {
        evidence.set(.imageInput, supported: true, source: .discovery)
        inputModalities.insert("image")
      }
      if tags.contains("file-input") {
        evidence.set(.fileInput, supported: true, source: .discovery)
        inputModalities.insert("file")
      }
      if tags.contains("tool-use") || tags.contains("tools") {
        evidence.set(.tools, supported: true, source: .discovery)
        supportedParameters.insert("tools")
      }
      if tags.contains("reasoning") {
        evidence.set(.reasoning, supported: true, source: .discovery)
        supportedParameters.insert("reasoning")
      }
    }
    if definition.behavior == .deepSeek, let effortWire = wire.effort {
      var parsedEfforts: [ReasoningEffort] = []
      for rawLevel in effortWire.supportedLevels ?? [] {
        if let level = ReasoningEffort(rawValue: rawLevel.lowercased()),
          !parsedEfforts.contains(level)
        {
          parsedEfforts.append(level)
        }
      }
      if !parsedEfforts.isEmpty {
        let fallbackEffort: ReasoningEffort? = parsedEfforts.contains(.high) ? .high : parsedEfforts.first
        let defaultEffort = Self.parsedEffort(effortWire.defaultLevel, allowed: parsedEfforts)
          ?? fallbackEffort
        evidence.set(.reasoning, supported: true, source: .discovery)
        evidence.reasoningControl = ModelReasoningControl(
          kind: .efforts,
          efforts: parsedEfforts,
          defaultEffort: defaultEffort,
          allowsOff: true,
          offWireValue: "disabled",
          source: .discovery
        )
        supportedParameters.formUnion(["thinking", "reasoning_effort"])
      }
    }
    let contextWindow = Self.firstPositive(
      wire.contextLength,
      wire.maxContextLength,
      wire.contextWindow,
      wire.topProvider?.contextLength
    )
    let outputLimit = Self.firstPositive(
      wire.maxOutputTokens,
      wire.maxCompletionTokens,
      wire.maxTokens,
      wire.topProvider?.maxCompletionTokens
    )
    if definition.behavior == .openRouter || definition.behavior == .vercelAI {
      if let reasoningWire = wire.reasoning {
        let rawLevels = reasoningWire.supportedEfforts ?? []
        let hasNone = rawLevels.contains { $0.lowercased() == "none" }
        var parsedEfforts: [ReasoningEffort] = []
        for rawLevel in rawLevels {
          if let level = ReasoningEffort(rawValue: rawLevel.lowercased()),
            !parsedEfforts.contains(level)
          {
            parsedEfforts.append(level)
          }
        }
        let allowsOff = reasoningWire.mandatory == true
          ? false
          : (reasoningWire.mandatory == false || hasNone)
        let offWireValue: String? = allowsOff ? (hasNone ? "none" : "disabled") : nil
        let defaultEffort = Self.parsedEffort(reasoningWire.defaultEffort, allowed: parsedEfforts)
        let budget: ReasoningBudgetControl?
        if reasoningWire.supportsMaxTokens == true, outputLimit == nil || (outputLimit ?? 0) >= 1_024 {
          let defaultTokens = max(1_024, min(2_048, outputLimit ?? 2_048))
          budget = .init(minimum: 1_024, maximum: outputLimit, defaultTokens: defaultTokens)
        } else {
          budget = nil
        }
        let control: ModelReasoningControl
        if !parsedEfforts.isEmpty {
          control = ModelReasoningControl(
            kind: .efforts,
            efforts: parsedEfforts,
            defaultEffort: defaultEffort,
            allowsOff: allowsOff,
            offWireValue: offWireValue,
            budget: budget,
            combinesEffortAndBudget: false,
            source: .discovery
          )
        } else if let budget {
          control = ModelReasoningControl(
            kind: .budget,
            allowsOff: allowsOff,
            offWireValue: offWireValue,
            budget: budget,
            source: .discovery
          )
        } else {
          control = ModelReasoningControl(
            kind: .fixed,
            allowsOff: allowsOff,
            offWireValue: offWireValue,
            source: .discovery
          )
        }
        evidence.set(.reasoning, supported: true, source: .discovery)
        evidence.reasoningControl = control
        supportedParameters.insert("reasoning")
      } else if supportedParameters.contains("reasoning") {
        evidence.reasoningControl = ModelReasoningControl(
          kind: .efforts,
          efforts: [.low, .medium, .high],
          defaultEffort: nil,
          allowsOff: false,
          source: .discovery
        )
      }
    }
    if contextWindow != nil { evidence.contextWindowSource = .discovery }
    if outputLimit != nil { evidence.maxOutputTokensSource = .discovery }
    let resolvedDisplayName: String = {
      if let displayName = wire.displayName?.trimmingCharacters(in: .whitespacesAndNewlines),
        !displayName.isEmpty
      {
        return displayName
      }
      if let name = wire.name?.trimmingCharacters(in: .whitespacesAndNewlines), !name.isEmpty {
        return name
      }
      return wire.id
    }()
    var promptPricePerToken = wire.pricing?.prompt
    var completionPricePerToken = wire.pricing?.completion
    var cachedInputPricePerToken = wire.pricing?.cachedInput
    if definition.behavior == .vercelAI, let pricing = wire.pricing {
      if promptPricePerToken == nil, let input = pricing.inputPerMillion?.value {
        promptPricePerToken = ChatBilling.decimalString(input)
      }
      if completionPricePerToken == nil, let output = pricing.outputPerMillion?.value {
        completionPricePerToken = ChatBilling.decimalString(output)
      }
    }
    if definition.behavior == .together, let pricing = wire.pricing,
      (pricing.hourly?.value ?? 0) == 0,
      ((pricing.inputPerMillion?.value ?? 0) > 0 || (pricing.outputPerMillion?.value ?? 0) > 0)
    {
      if promptPricePerToken == nil, let input = pricing.inputPerMillion?.value {
        promptPricePerToken = ChatBilling.decimalString(input / 1_000_000)
      }
      if completionPricePerToken == nil, let output = pricing.outputPerMillion?.value {
        completionPricePerToken = ChatBilling.decimalString(output / 1_000_000)
      }
      if cachedInputPricePerToken == nil, let cached = pricing.cachedInputPerMillion?.value {
        cachedInputPricePerToken = ChatBilling.decimalString(cached / 1_000_000)
      }
    }
    return ProviderModel(
      providerID: definition.id,
      id: ModelID(rawValue: wire.id),
      displayName: resolvedDisplayName,
      contextWindow: contextWindow,
      maxOutputTokens: outputLimit,
      supportedParameters: supportedParameters,
      inputModalities: inputModalities,
      outputModalities: Set(rawOutputModalities ?? ["text"]),
      promptPricePerToken: promptPricePerToken,
      completionPricePerToken: completionPricePerToken,
      capabilityEvidence: evidence,
      cachedInputPricePerToken: cachedInputPricePerToken,
      cacheWritePricePerToken: wire.pricing?.cacheWrite,
      hasAdditionalPricingDimensions: wire.pricing?.hasAdditionalPricingDimensions,
      releasedAt: wire.created?.date ?? wire.createdAt?.date
    )
  }

  private static func firstPositive(_ candidates: Int?...) -> Int? {
    for value in candidates {
      if let value, value > 0 { return value }
    }
    return nil
  }

  private static func parsedEffort(
    _ raw: String?,
    allowed: [ReasoningEffort]
  ) -> ReasoningEffort? {
    guard let raw, let level = ReasoningEffort(rawValue: raw.lowercased()),
      allowed.contains(level)
    else { return nil }
    return level
  }

  public func generate(request: ProviderRequest, account: ResolvedProviderAccount) async throws
    -> ProviderResponse
  {
    let validated = try validate(request: request, account: account)
    let baseURL = account.kind.normalizedBaseURL(
      account.baseURLOverride ?? definition.defaultBaseURL)
    let url = try ProviderHTTP.endpoint(
      baseURL: baseURL,
      path: definition.chatCompletionsPath,
      allowsLocalHTTP: definition.allowsLocalHTTP
    )
    var urlRequest = try makeRequest(
      url: url, method: "POST", account: account, acceptsEventStream: false)
    urlRequest.httpBody = try JSONEncoder.providerEncoder.encode(
      JSONValue.object(requestBody(validated, streaming: false)))
    let response = try await transport.data(for: urlRequest)
    try validate(response)
    let decoded: ChatCompletionResponse
    do {
      decoded = try JSONDecoder.provider.decode(ChatCompletionResponse.self, from: response.data)
    } catch {
      throw ProviderError.invalidResponse
    }
    if let error = decoded.error, error.hasContent {
      throw ProviderError.provider(status: response.statusCode, message: error.displayMessage)
    }
    let message = decoded.choices.first?.message
    let text = message?.textContent ?? ""
    let reasoning = message?.normalizedReasoning ?? ""
    let rawToolCalls = message?.toolCalls ?? []
    let clientToolWires = rawToolCalls.filter { !$0.isServerManagedToolCall }
    let serverToolWires = rawToolCalls.filter(\.isServerManagedToolCall)
    let toolCalls = try normalizedToolCalls(clientToolWires)
    let finishReason = decoded.choices.first?.finishReason
    let reasoningDetailValues = (message?.reasoningDetails ?? [])
      .filter { !$0.rawObject.isEmpty }
      .map { JSONValue.object($0.rawObject) }
    let toolContinuation: ProviderToolContinuation? =
      definition.behavior == .openRouter && !reasoningDetailValues.isEmpty
      ? ProviderToolContinuation(
        apiFamily: .openAIChatCompletions,
        payload: .array(reasoningDetailValues)
      )
      : nil
    var citations: [ChatCitation] = []
    appendCitations(from: message?.annotations, topLevelURLs: decoded.citations, into: &citations)
    citations = Self.normalizeCitationOffsets(citations, in: text)
    var webSearches: [ChatWebSearchActivity] = []
    for (index, wire) in serverToolWires.enumerated() {
      let id = wire.id?.trimmingCharacters(in: .whitespacesAndNewlines)
      let query = Self.extractSearchQuery(fromArguments: wire.function?.arguments)
      Self.upsertWebSearch(
        ChatWebSearchActivity(
          id: (id?.isEmpty == false ? id : nil) ?? "server-web-search-\(index)",
          query: query,
          status: .completed
        ),
        into: &webSearches
      )
    }
    for (index, wire) in (message?.serverToolCalls ?? []).enumerated() where wire.isWebSearch {
      if let activity = Self.webSearchActivity(from: wire, fallbackIndex: index, defaultStatus: .completed) {
        Self.upsertWebSearch(activity, into: &webSearches)
      }
    }
    if webSearches.isEmpty,
      validated.options.webSearch?.enabled == true,
      !citations.isEmpty,
      definition.behavior == .openRouter || definition.behavior == .deepSeek
    {
      webSearches.append(
        ChatWebSearchActivity(
          id: "web-search-citations",
          query: nil,
          status: .completed,
          resultCount: citations.count
        )
      )
    }
    let hasVisibleText = !text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    let hasReasoning = !reasoning.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    if !hasVisibleText, toolCalls.isEmpty,
      let stopError = terminalEmptyOutputError(finishReason: finishReason, isStreaming: false)
    {
      throw stopError
    }
    guard hasVisibleText || hasReasoning || !toolCalls.isEmpty else {
      throw ProviderError.emptyOutput
    }
    let metadata = responseMetadata(response.headers, decoded)
    let normalizedUsage = finalizedUsage(
      decoded.usage?.normalized,
      webSearches: webSearches,
      metadata: metadata
    )
    return .init(
      id: decoded.id,
      text: text,
      reasoning: reasoning,
      providerID: definition.id,
      accountID: account.id,
      modelID: ModelID(rawValue: decoded.model ?? validated.model.rawValue),
      finishReason: finishReason,
      usage: normalizedUsage,
      metadata: metadata,
      toolCalls: toolCalls,
      toolContinuation: toolContinuation,
      citations: citations,
      webSearches: webSearches
    )
  }

  public func stream(request: ProviderRequest, account: ResolvedProviderAccount)
    -> AsyncThrowingStream<ProviderStreamEvent, Error>
  {
    AsyncThrowingStream { continuation in
      let task = Task { @Sendable in
        do {
          let validated = try validate(request: request, account: account)
          let baseURL = account.kind.normalizedBaseURL(
            account.baseURLOverride ?? definition.defaultBaseURL)
          let url = try ProviderHTTP.endpoint(
            baseURL: baseURL,
            path: definition.chatCompletionsPath,
            allowsLocalHTTP: definition.allowsLocalHTTP
          )
          var urlRequest = try makeRequest(
            url: url, method: "POST", account: account, acceptsEventStream: true)
          urlRequest.httpBody = try JSONEncoder.providerEncoder.encode(
            JSONValue.object(requestBody(validated, streaming: true)))
          let stream = try await transport.stream(for: urlRequest)
          guard (200..<300).contains(stream.statusCode) else {
            var data = Data()
            for try await chunk in stream.chunks { data.append(chunk) }
            throw mapHTTPError(status: stream.statusCode, headers: stream.headers, data: data)
          }

          var decoder = SSEDecoder()
          var text = ""
          var reasoning = ""
          var usage: ProviderUsage?
          var finishReason: String?
          var responseID: String?
          var modelID = validated.model
          var completed = false
          var metadata = responseMetadata(stream.headers, nil)
          var toolFragments: [Int: OpenAIToolCallAccumulator] = [:]
          var serverSearchFragments: [Int: OpenAIServerSearchAccumulator] = [:]
          var reasoningDetailsAccumulator = OpenRouterReasoningDetailsAccumulator()
          var citations: [ChatCitation] = []
          var webSearches: [ChatWebSearchActivity] = []

          for try await chunk in stream.chunks {
            try Task.checkCancellation()
            for event in try decoder.append(chunk) {
              try processStreamEvent(
                event,
                continuation: continuation,
                text: &text,
                reasoning: &reasoning,
                usage: &usage,
                finishReason: &finishReason,
                responseID: &responseID,
                modelID: &modelID,
                completed: &completed,
                metadata: &metadata,
                toolFragments: &toolFragments,
                serverSearchFragments: &serverSearchFragments,
                reasoningDetailsAccumulator: &reasoningDetailsAccumulator,
                citations: &citations,
                webSearches: &webSearches
              )
            }
          }
          for event in try decoder.finish() {
            try processStreamEvent(
              event,
              continuation: continuation,
              text: &text,
              reasoning: &reasoning,
              usage: &usage,
              finishReason: &finishReason,
              responseID: &responseID,
              modelID: &modelID,
              completed: &completed,
              metadata: &metadata,
              toolFragments: &toolFragments,
              serverSearchFragments: &serverSearchFragments,
              reasoningDetailsAccumulator: &reasoningDetailsAccumulator,
              citations: &citations,
              webSearches: &webSearches
            )
          }
          guard completed || finishReason != nil else {
            throw ProviderError.prematureStreamEnd
          }
          for index in webSearches.indices where webSearches[index].status == .searching {
            webSearches[index].status = .completed
          }
          if webSearches.isEmpty,
            validated.options.webSearch?.enabled == true,
            !citations.isEmpty,
            definition.behavior == .openRouter || definition.behavior == .deepSeek
          {
            let fallback = ChatWebSearchActivity(
              id: "web-search-citations",
              query: nil,
              status: .completed,
              resultCount: citations.count
            )
            webSearches.append(fallback)
            continuation.yield(.webSearchActivity(fallback))
          }
          let toolCalls = try normalizedToolCalls(toolFragments)
          let hasVisibleText = !text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
          let hasReasoning = !reasoning.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
          if !hasVisibleText, toolCalls.isEmpty,
            let stopError = terminalEmptyOutputError(finishReason: finishReason, isStreaming: true)
          {
            throw stopError
          }
          guard hasVisibleText || hasReasoning || !toolCalls.isEmpty else {
            throw ProviderError.emptyOutput
          }
          let accumulatedDetails = reasoningDetailsAccumulator.values
          let toolContinuation: ProviderToolContinuation? =
            definition.behavior == .openRouter && !accumulatedDetails.isEmpty
            ? ProviderToolContinuation(
              apiFamily: .openAIChatCompletions,
              payload: .array(accumulatedDetails)
            )
            : nil
          let resolvedUsage = finalizedUsage(usage, webSearches: webSearches, metadata: metadata)
          if let resolvedUsage, resolvedUsage != usage {
            usage = resolvedUsage
            continuation.yield(.usage(resolvedUsage))
          }
          let resolvedCitations = Self.normalizeCitationOffsets(citations, in: text)
          continuation.yield(
            .completed(
              .init(
                id: responseID,
                text: text,
                reasoning: reasoning,
                providerID: definition.id,
                accountID: account.id,
                modelID: modelID,
                finishReason: finishReason,
                usage: resolvedUsage,
                metadata: metadata,
                toolCalls: toolCalls,
                toolContinuation: toolContinuation,
                citations: resolvedCitations,
                webSearches: webSearches
              )
            )
          )
          continuation.finish()
        } catch {
          continuation.finish(throwing: error)
        }
      }
      continuation.onTermination = { @Sendable _ in task.cancel() }
    }
  }

  private func processStreamEvent(
    _ event: ServerSentEvent,
    continuation: AsyncThrowingStream<ProviderStreamEvent, Error>.Continuation,
    text: inout String,
    reasoning: inout String,
    usage: inout ProviderUsage?,
    finishReason: inout String?,
    responseID: inout String?,
    modelID: inout ModelID,
    completed: inout Bool,
    metadata: inout [String: String],
    toolFragments: inout [Int: OpenAIToolCallAccumulator],
    serverSearchFragments: inout [Int: OpenAIServerSearchAccumulator],
    reasoningDetailsAccumulator: inout OpenRouterReasoningDetailsAccumulator,
    citations: inout [ChatCitation],
    webSearches: inout [ChatWebSearchActivity]
  ) throws {
    let trimmed = event.data.trimmingCharacters(in: .whitespacesAndNewlines)
    guard !trimmed.isEmpty else { return }
    if trimmed == "[DONE]" {
      completed = true
      return
    }
    guard let payload = trimmed.data(using: .utf8) else {
      throw ProviderError.invalidResponse
    }
    let decoded: ChatCompletionChunk
    do {
      decoded = try JSONDecoder.provider.decode(ChatCompletionChunk.self, from: payload)
    } catch {
      throw ProviderError.invalidResponse
    }
    if let error = decoded.error, error.hasContent {
      throw ProviderError.midStreamProvider(code: error.code, message: error.displayMessage)
    }
    if let value = decoded.id { responseID = value }
    if let value = decoded.model { modelID = ModelID(rawValue: value) }
    var incomingMetadata = responseMetadata([:], decoded)
    // Running usage/cost events are not receipts. Only the final usage
    // event or a terminating choice can supply an authoritative total.
    if decoded.usage != nil {
      metadata.removeValue(forKey: "openrouter.costUSD")
      metadata.removeValue(forKey: ChatBilling.reportedCostCompleteKey)
    }
    if !decoded.choices.isEmpty && !decoded.choices.contains(where: { $0.finishReason != nil }) {
      incomingMetadata.removeValue(forKey: "openrouter.costUSD")
      incomingMetadata.removeValue(forKey: ChatBilling.reportedCostCompleteKey)
    }
    metadata.merge(incomingMetadata) { _, new in new }
    if let value = decoded.usage?.normalized {
      usage = value
      continuation.yield(.usage(value))
    }
    if let choice = decoded.choices.first {
      if let value = choice.finishReason { finishReason = value }
      if let delta = choice.delta.textDelta, !delta.isEmpty {
        text += delta
        continuation.yield(.textDelta(delta))
      }
      if definition.behavior == .openRouter, let details = choice.delta.reasoningDetails {
        for detail in details {
          reasoningDetailsAccumulator.append(detail)
        }
      }
      for delta in choice.delta.reasoningFragments where !delta.isEmpty {
        reasoning += delta
        continuation.yield(.reasoningDelta(delta))
      }
      for fragment in choice.delta.toolCalls ?? [] {
        let index: Int
        if let explicitIndex = fragment.index {
          index = explicitIndex
        } else if let incomingID = fragment.id, !incomingID.isEmpty {
          if let existingIndex = serverSearchFragments.first(where: { $0.value.id == incomingID })?.key {
            index = existingIndex
          } else if let existingIndex = toolFragments.first(where: { $0.value.id == incomingID })?.key {
            index = existingIndex
          } else {
            let maxToolIndex = max(toolFragments.keys.max() ?? -1, serverSearchFragments.keys.max() ?? -1)
            index = maxToolIndex + 1
          }
        } else {
          index = max(toolFragments.keys.max() ?? -1, serverSearchFragments.keys.max() ?? -1)
            >= 0 ? max(toolFragments.keys.max() ?? -1, serverSearchFragments.keys.max() ?? -1) : 0
        }
        if fragment.isServerManagedToolCall || serverSearchFragments[index] != nil {
          var accumulator = serverSearchFragments[index]
            ?? OpenAIServerSearchAccumulator(id: fragment.id ?? "server-web-search-\(index)")
          if let value = fragment.id, !value.isEmpty { accumulator.id = value }
          if let value = fragment.function?.arguments { accumulator.arguments += value }
          serverSearchFragments[index] = accumulator
          let query = Self.extractSearchQuery(fromArguments: accumulator.arguments)
          let activity = ChatWebSearchActivity(
            id: accumulator.id,
            query: query,
            status: .searching
          )
          Self.upsertWebSearch(activity, into: &webSearches)
          continuation.yield(.webSearchActivity(activity))
        } else {
          var accumulator = toolFragments[index] ?? OpenAIToolCallAccumulator()
          if let value = fragment.id, !value.isEmpty { accumulator.id = value }
          if let value = fragment.function?.name, !value.isEmpty { accumulator.name = value }
          if let value = fragment.function?.arguments { accumulator.arguments += value }
          toolFragments[index] = accumulator
        }
      }
      for (index, wire) in (choice.delta.serverToolCalls ?? choice.message?.serverToolCalls ?? []).enumerated()
        where wire.isWebSearch
      {
        if let activity = Self.webSearchActivity(from: wire, fallbackIndex: index, defaultStatus: .searching) {
          Self.upsertWebSearch(activity, into: &webSearches)
          continuation.yield(.webSearchActivity(activity))
        }
      }
      appendCitations(
        from: choice.delta.annotations ?? choice.message?.annotations,
        topLevelURLs: decoded.citations,
        into: &citations
      )
    } else if let urls = decoded.citations {
      appendCitations(from: nil, topLevelURLs: urls, into: &citations)
    }
  }

  private func finalizedUsage(
    _ usage: ProviderUsage?,
    webSearches: [ChatWebSearchActivity],
    metadata: [String: String]
  ) -> ProviderUsage? {
    let completedSearches = webSearches.filter { $0.status != .failed }.count
    guard completedSearches > 0 else { return usage }
    var resolved = usage ?? ProviderUsage()
    if resolved.webSearchCount == nil || (resolved.webSearchCount ?? 0) == 0 {
      resolved.webSearchCount = completedSearches
    }
    if definition.behavior == .openRouter,
      ChatBilling.providerReportedCost(from: metadata) == nil
    {
      resolved.hasUnpricedCharges = true
    }
    return resolved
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

  private static func extractSearchQuery(fromArguments raw: String?) -> String? {
    guard let raw = raw?.trimmingCharacters(in: .whitespacesAndNewlines), !raw.isEmpty,
      let parsed = try? JSONValue.parseJSONString(raw),
      case .object(let dict) = parsed,
      case .string(let query)? = dict["query"]
    else { return nil }
    let trimmed = query.trimmingCharacters(in: .whitespacesAndNewlines)
    return trimmed.isEmpty ? nil : trimmed
  }

  private static func webSearchActivity(
    from wire: ServerToolCallWire,
    fallbackIndex: Int,
    defaultStatus: ChatWebSearchStatus
  ) -> ChatWebSearchActivity? {
    let rawID = wire.id?.trimmingCharacters(in: .whitespacesAndNewlines)
    let id = (rawID?.isEmpty == false ? rawID : nil) ?? "server-web-search-\(fallbackIndex)"
    let inputQuery: String? = {
      if let raw = wire.query?.trimmingCharacters(in: .whitespacesAndNewlines), !raw.isEmpty {
        return raw
      }
      if case .object(let dict)? = wire.input,
        case .string(let raw)? = dict["query"]
      {
        let trimmed = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        return trimmed.isEmpty ? nil : trimmed
      }
      return extractSearchQuery(fromArguments: wire.arguments)
    }()
    let status: ChatWebSearchStatus = switch wire.status?.lowercased() {
    case "failed", "error": .failed
    case "completed", "done", "succeeded": .completed
    case "in_progress", "searching", "running": .searching
    default: defaultStatus
    }
    return ChatWebSearchActivity(id: id, query: inputQuery, status: status)
  }

  private static func normalizeCitationOffsets(
    _ citations: [ChatCitation],
    in text: String
  ) -> [ChatCitation] {
    guard !citations.isEmpty, !text.isEmpty else { return citations }
    return citations.map { citation in
      var normalized = citation
      if let rawStart = citation.startIndex {
        normalized.startIndex = ChatCitationOffsets.utf16Offset(
          fromUnicodeScalarOffset: rawStart,
          in: text
        )
      }
      if let rawEnd = citation.endIndex {
        normalized.endIndex = ChatCitationOffsets.utf16Offset(
          fromUnicodeScalarOffset: rawEnd,
          in: text
        )
      }
      return normalized
    }
  }

  private func appendCitations(
    from annotations: [MessageAnnotationWire]?,
    topLevelURLs: [String]?,
    into citations: inout [ChatCitation]
  ) {
    for annotation in annotations ?? [] {
      guard let citation = annotation.normalizedCitation else { continue }
      if !citations.contains(citation) {
        citations.append(citation)
      }
    }
    for rawURL in topLevelURLs ?? [] {
      let trimmed = rawURL.trimmingCharacters(in: .whitespacesAndNewlines)
      guard !trimmed.isEmpty else { continue }
      if !citations.contains(where: { $0.url == trimmed }) {
        citations.append(ChatCitation(url: trimmed))
      }
    }
  }

  private func normalizedToolCalls(_ wires: [ToolCallWire]) throws -> [ChatToolCall] {
    try wires.enumerated().map { offset, wire in
      guard let id = wire.id, !id.isEmpty,
        let name = wire.function?.name, !name.isEmpty
      else {
        throw ProviderError.invalidResponse
      }
      let arguments = try parseToolArguments(wire.function?.arguments)
      return ChatToolCall(id: id, name: name, arguments: arguments)
    }
  }

  private func normalizedToolCalls(
    _ fragments: [Int: OpenAIToolCallAccumulator]
  ) throws -> [ChatToolCall] {
    try fragments.keys.sorted().map { index in
      guard let value = fragments[index],
        let id = value.id, !id.isEmpty,
        let name = value.name, !name.isEmpty
      else {
        throw ProviderError.invalidResponse
      }
      return ChatToolCall(
        id: id,
        name: name,
        arguments: try parseToolArguments(value.arguments)
      )
    }
  }

  private func terminalEmptyOutputError(
    finishReason: String?,
    isStreaming: Bool
  ) -> ProviderError? {
    let normalized = finishReason?.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
    let message: String
    switch normalized {
    case "content_filter":
      message = "The response was blocked by the provider's content filter."
    case "length":
      message = "The model reached the maximum output token limit before producing a response."
    default:
      return nil
    }
    if isStreaming {
      return .midStreamProvider(code: normalized, message: message)
    }
    return .provider(status: 200, message: message)
  }

  private func parseToolArguments(_ raw: String?) throws -> JSONValue {
    let value = (raw ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
    guard !value.isEmpty else { return .object([:]) }
    return try JSONValue.parseJSONString(value)
  }

  /// Meta's `GET /v1/models` mixes Muse chat/reasoning models with image
  /// generation, speech transcription, and vision segmentation models.
  private static func isLikelyMetaChatModel(id: String) -> Bool {
    let lowered = id.lowercased()
    let nonChatSubstrings = [
      "image", "voice", "transcribe", "whisper", "embed", "rerank",
      "moderation", "guard", "video",
    ]
    if nonChatSubstrings.contains(where: { lowered.contains($0) }) {
      return false
    }
    let tokens = Set(
      lowered.split { $0 == "/" || $0 == "-" || $0 == "_" || $0 == "." }.map(String.init)
    )
    let nonChatTokens: Set<String> = ["asr", "tts", "stt", "sam"]
    return tokens.isDisjoint(with: nonChatTokens)
  }

  /// NVIDIA's `GET /v1/models` mixes chat/VLM LLMs with embeddings, rerankers,
  /// diffusion, OCR/parse, speech, guardrails, and domain-specific NIMs.
  private static func isLikelyNVIDIAChatModel(id: String) -> Bool {
    let lowered = id.lowercased()
    let nonChatSubstrings = [
      "embed", "rerank", "reward", "guard", "safety", "shield", "steerlm",
      "moderation", "jailbreak", "topic-control", "parse", "deplot",
      "stable-diffusion", "edify", "trellis", "cosmos", "consistory",
      "grounding-dino", "dinov2", "retinanet", "yolov", "parakeet", "canary",
      "magpie", "fastpitch", "whisper", "audio2face", "boltz", "alphafold",
      "openfold", "esmfold", "diffdock", "molmim", "genmol", "corrdiff",
      "fourcastnet", "proteinmpnn", "rfdiffusion", "bionemo", "nvclip",
      "streampetr", "ocdrnet", "ocdnet", "paddleocr", "visual-changenet",
      "mask-rcnn",
    ]
    if nonChatSubstrings.contains(where: { lowered.contains($0) }) {
      return false
    }
    let tokens = Set(
      lowered.split { $0 == "/" || $0 == "-" || $0 == "_" || $0 == "." }.map(String.init)
    )
    let nonChatTokens: Set<String> = [
      "tts", "asr", "ocr", "bge", "e5", "clip", "sdxl", "flux", "sam2", "esm2", "evo2", "riva",
    ]
    return tokens.isDisjoint(with: nonChatTokens)
  }

  /// Groq's `GET /openai/v1/models` mixes chat LLMs with speech-to-text,
  /// text-to-speech, and safety guard models.
  private static func isLikelyGroqChatModel(id: String) -> Bool {
    let lowered = id.lowercased()
    let nonChatSubstrings = [
      "whisper", "playai-tts", "orpheus", "distil-whisper",
      "llama-guard", "prompt-guard", "safeguard", "embed", "rerank",
    ]
    if nonChatSubstrings.contains(where: { lowered.contains($0) }) {
      return false
    }
    let tokens = Set(
      lowered.split { $0 == "/" || $0 == "-" || $0 == "_" || $0 == "." }.map(String.init)
    )
    let nonChatTokens: Set<String> = ["tts", "asr", "stt"]
    return tokens.isDisjoint(with: nonChatTokens)
  }

  /// Fallback filter for Together AI model entries that omit the `type` field.
  private static func isLikelyTogetherChatModel(id: String) -> Bool {
    let lowered = id.lowercased()
    let nonChatSubstrings = [
      "whisper", "flux", "stable-diffusion", "m2-bert", "uae-large",
      "embed", "rerank", "moderation", "llama-guard", "virtueguard",
      "cartesia", "kokoro", "orpheus",
    ]
    if nonChatSubstrings.contains(where: { lowered.contains($0) }) {
      return false
    }
    let tokens = Set(
      lowered.split { $0 == "/" || $0 == "-" || $0 == "_" || $0 == "." }.map(String.init)
    )
    let nonChatTokens: Set<String> = ["tts", "asr", "stt", "bge", "sdxl"]
    return tokens.isDisjoint(with: nonChatTokens)
  }

  /// Fallback filter for Fireworks AI model entries that omit `supports_chat`.
  private static func isLikelyFireworksChatModel(id: String) -> Bool {
    let lowered = id.lowercased()
    let nonChatSubstrings = [
      "whisper", "flux", "stable-diffusion", "embed", "rerank", "nomic",
      "llama-guard", "shieldgemma", "moderation", "playground-v", "japanese-stable",
      "ssd-1b", "kandinsky",
    ]
    if nonChatSubstrings.contains(where: { lowered.contains($0) }) {
      return false
    }
    let tokens = Set(
      lowered.split { $0 == "/" || $0 == "-" || $0 == "_" || $0 == "." }.map(String.init)
    )
    let nonChatTokens: Set<String> = ["tts", "asr", "stt", "bge", "sdxl", "sd3", "rune"]
    return tokens.isDisjoint(with: nonChatTokens)
  }

  /// OpenRouter's `GET /api/v1/models` includes `:batch`-only models whose
  /// `endpoints` only expose `/api/v1/batches` and fail for interactive chat.
  private static func isOpenRouterInteractiveChatModel(_ wire: ModelWire) -> Bool {
    if wire.id.trimmingCharacters(in: .whitespacesAndNewlines).lowercased().hasSuffix(":batch") {
      return false
    }
    if let endpoints = wire.endpoints, !endpoints.isEmpty {
      return endpoints.contains { endpoint in
        let normalized = endpoint.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        return normalized.hasSuffix("/chat/completions") || normalized == "chat/completions"
      }
    }
    return true
  }

  /// Vercel AI Gateway's `GET /v1/models` mixes `"language"` chat models with
  /// `"embedding"`, `"image"`, and `"video"` models.
  private static func isVercelInteractiveChatModel(_ wire: ModelWire) -> Bool {
    if let type = wire.type?.trimmingCharacters(in: .whitespacesAndNewlines).lowercased(),
      !type.isEmpty
    {
      return type == "language" || type == "chat"
    }
    let lowered = wire.id.lowercased()
    let nonChatSubstrings = [
      "embed", "rerank", "imagen", "flux", "dall-e", "whisper", "moderation",
      "video", "veo", "sora", "kling",
    ]
    if nonChatSubstrings.contains(where: { lowered.contains($0) }) {
      return false
    }
    let tokens = Set(
      lowered.split { $0 == "/" || $0 == "-" || $0 == "_" || $0 == "." }.map(String.init)
    )
    let nonChatTokens: Set<String> = ["tts", "asr", "stt"]
    return tokens.isDisjoint(with: nonChatTokens)
  }
}

private struct OpenAIServerSearchAccumulator: Sendable {
  var id: String
  var arguments = ""
}

private struct OpenAIToolCallAccumulator: Sendable {
  var id: String?
  var name: String?
  var arguments = ""
}

private struct OpenRouterReasoningDetailsAccumulator: Sendable {
  private var blocks: [[String: JSONValue]] = []

  var values: [JSONValue] {
    blocks.map(JSONValue.object)
  }

  mutating func append(_ detail: ReasoningDetailWire) {
    let incoming = detail.rawObject
    guard !incoming.isEmpty else { return }

    let incomingType = detail.type
    let incomingIndex = detail.index
    let incomingID = detail.id

    if incomingType == "reasoning.encrypted" {
      if let matchIndex = blocks.lastIndex(where: { block in
        guard case .string("reasoning.encrypted")? = block["type"] else { return false }
        if let incomingID, case .string(let existingID)? = block["id"] {
          return existingID == incomingID
        }
        if let incomingIndex, case .number(let existingIndex)? = block["index"] {
          return Int(existingIndex) == incomingIndex && incomingID == nil
        }
        return false
      }) {
        mergeEncrypted(incoming, into: &blocks[matchIndex])
      } else {
        blocks.append(incoming)
      }
      return
    }

    if let matchIndex = blocks.lastIndex(where: { block in
      let existingType = stringField("type", in: block)
      guard existingType == incomingType else { return false }
      if let incomingIndex {
        if case .number(let existingIndex)? = block["index"] {
          return Int(existingIndex) == incomingIndex
        }
        return false
      }
      if let incomingID {
        return stringField("id", in: block) == incomingID
      }
      return incomingType == "reasoning.text" || incomingType == "reasoning.summary"
    }) {
      mergeTextual(incoming, into: &blocks[matchIndex])
    } else {
      blocks.append(incoming)
    }
  }

  private func stringField(_ key: String, in object: [String: JSONValue]) -> String? {
    if case .string(let value)? = object[key] { return value }
    return nil
  }

  private func mergeTextual(
    _ incoming: [String: JSONValue],
    into existing: inout [String: JSONValue]
  ) {
    for (key, value) in incoming {
      switch key {
      case "text", "summary", "signature":
        if case .string(let addition) = value, !addition.isEmpty {
          if case .string(let current)? = existing[key] {
            existing[key] = .string(current + addition)
          } else {
            existing[key] = .string(addition)
          }
        }
      default:
        if existing[key] == nil || existing[key] == .null {
          existing[key] = value
        }
      }
    }
  }

  private func mergeEncrypted(
    _ incoming: [String: JSONValue],
    into existing: inout [String: JSONValue]
  ) {
    for (key, value) in incoming {
      if key == "data" {
        if case .string(let addition) = value, !addition.isEmpty {
          if case .string(let current)? = existing[key], !current.isEmpty {
            if current != addition {
              existing[key] = .string(current + addition)
            }
          } else {
            existing[key] = .string(addition)
          }
        }
      } else if existing[key] == nil || existing[key] == .null {
        existing[key] = value
      }
    }
  }
}
