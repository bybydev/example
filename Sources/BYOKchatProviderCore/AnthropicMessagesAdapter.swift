import Foundation

#if canImport(FoundationNetworking)
  import FoundationNetworking
#endif

public struct AnthropicMessagesAdapter: ProviderAdapter, Sendable {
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
    let capabilities = ModelCapabilityResolver.resolve(kind: definition.capabilityKind, modelID: model)
    let control = capabilities.reasoning
    let probeReasoning: ReasoningOptions?
    let preferredMaxTokens: Int
    if control.allowsOff {
      probeReasoning = .init(enabled: false)
      preferredMaxTokens = 64
    } else if control.kind == .efforts, let lowest = control.efforts.first {
      probeReasoning = .init(enabled: true, effort: lowest, excludeFromResponse: true)
      preferredMaxTokens = 512
    } else if control.kind == .unsupported {
      probeReasoning = nil
      preferredMaxTokens = 64
    } else {
      // Unknown or fixed-reasoning future models may think by default.
      probeReasoning = nil
      preferredMaxTokens = 512
    }
    let probeMaxTokens: Int
    if let modelMaximum = capabilities.maxOutputTokens, modelMaximum > 0 {
      probeMaxTokens = min(preferredMaxTokens, modelMaximum)
    } else {
      probeMaxTokens = preferredMaxTokens
    }

    _ = try await generate(
      request: .init(
        model: model,
        messages: [.init(role: .user, content: "Return exactly OK.")],
        options: .init(
          maxOutputTokens: probeMaxTokens,
          reasoning: probeReasoning
        )
      ),
      account: account
    )
  }

  public static func defaultMaxTokens(
    reasoning: ReasoningOptions?,
    capabilities: ResolvedModelCapabilities?
  ) -> Int {
    let alwaysOnReasoning: Bool = {
      guard reasoning == nil, let control = capabilities?.reasoning else { return false }
      return control.kind != .unknown && control.kind != .unsupported && !control.allowsOff
    }()
    let reasoningActive =
      alwaysOnReasoning
      || reasoning?.enabled == true
      || reasoning?.effort != nil
      || reasoning?.maxTokens != nil
    let preferred = reasoningActive ? 16_384 : 4_096
    if let modelMaximum = capabilities?.maxOutputTokens, modelMaximum > 0 {
      return min(preferred, modelMaximum)
    }
    return preferred
  }

  public func listModels(account: ResolvedProviderAccount) async throws -> [ProviderModel] {
    guard let path = definition.modelsPath else { return definition.seedModels }
    let baseEndpoint = try endpoint(for: account, path: path)

    var wires: [AnthropicModelWire] = []
    var seenCursors: Set<String> = []
    var afterID: String?
    let maxPages = 20

    for _ in 0..<maxPages {
      let pageURL = try modelsPageURL(baseEndpoint: baseEndpoint, afterID: afterID)
      let request = try makeRequest(url: pageURL, method: "GET", account: account, streaming: false)
      let response = try await transport.data(for: request)
      try validate(response)

      let decoded: AnthropicModelsResponse
      do {
        decoded = try JSONDecoder.provider.decode(AnthropicModelsResponse.self, from: response.data)
      } catch {
        throw ProviderError.invalidResponse
      }
      wires.append(contentsOf: decoded.data)

      guard decoded.hasMore == true,
        let next = decoded.lastID?.trimmingCharacters(in: .whitespacesAndNewlines),
        !next.isEmpty,
        seenCursors.insert(next).inserted
      else {
        break
      }
      afterID = next
    }

    let discovered = wires.map { wire in
      var evidence = ModelCapabilityEvidence()
      evidence.set(.imageInput, supported: wire.capabilities?.imageInput?.supported, source: .discovery)
      evidence.set(.fileInput, supported: wire.capabilities?.pdfInput?.supported, source: .discovery)
      evidence.set(.reasoning, supported: wire.capabilities?.thinking?.supported, source: .discovery)
      evidence.set(.textInput, supported: true, source: .adapter)
      evidence.set(.textOutput, supported: true, source: .adapter)
      evidence.set(.tools, supported: true, source: .adapter)
      if let value = wire.maxInputTokens, value > 0 { evidence.contextWindowSource = .discovery }
      if let value = wire.maxTokens, value > 0 { evidence.maxOutputTokensSource = .discovery }
      var modalities: Set<String> = ["text"]
      if wire.capabilities?.imageInput?.supported == true { modalities.insert("image") }
      if wire.capabilities?.pdfInput?.supported == true { modalities.insert("file") }
      var parameters: Set<String> = ["max_tokens", "tools"]
      if wire.capabilities?.thinking?.supported == true {
        parameters.formUnion(["thinking", "effort"])
      }
      return ProviderModel(
        providerID: definition.id,
        id: ModelID(rawValue: wire.id),
        displayName: wire.displayName ?? wire.id,
        contextWindow: wire.maxInputTokens.flatMap { $0 > 0 ? $0 : nil },
        maxOutputTokens: wire.maxTokens.flatMap { $0 > 0 ? $0 : nil },
        supportedParameters: parameters,
        inputModalities: modalities,
        outputModalities: ["text"],
        capabilityEvidence: evidence,
        releasedAt: wire.createdAt.flatMap(ProviderModelReleaseDateParser.parseISO8601)
      )
    }
    return mergeModels(seed: definition.seedModels, discovered: discovered)
  }

  private static let maxPauseTurnContinuations = 3

  public func generate(request: ProviderRequest, account: ResolvedProviderAccount) async throws
    -> ProviderResponse
  {
    let validated = try validateRequest(request, account: account)
    let url = try endpoint(for: account, path: definition.chatCompletionsPath)
    var body = try requestBody(validated, streaming: false)

    var text = ""
    var reasoning = ""
    var citations: [ChatCitation] = []
    var webSearches: [ChatWebSearchActivity] = []
    var allContentBlocks: [AnthropicContentBlock] = []
    var accumulatedUsage: ProviderUsage?
    var responseID: String?
    var modelID = validated.model
    var lastStopReason: String?
    var lastStopDetails: AnthropicStopDetails?
    var lastStatusCode = 200
    var lastToolCalls: [ChatToolCall] = []
    var pauseTurnCount = 0

    while true {
      try Task.checkCancellation()
      var urlRequest = try makeRequest(url: url, method: "POST", account: account, streaming: false)
      urlRequest.httpBody = try JSONEncoder.providerEncoder.encode(JSONValue.object(body))
      let response = try await transport.data(for: urlRequest)
      try validate(response)
      lastStatusCode = response.statusCode

      let decoded: AnthropicMessageResponse
      do {
        decoded = try JSONDecoder.provider.decode(AnthropicMessageResponse.self, from: response.data)
      } catch {
        throw ProviderError.invalidResponse
      }

      if let id = decoded.id { responseID = id }
      if let model = decoded.model { modelID = ModelID(rawValue: model) }
      lastStopReason = decoded.stopReason
      lastStopDetails = decoded.stopDetails

      let baseOffset = text.utf16.count
      let attemptText = decoded.content.compactMap { $0.type == "text" ? $0.text : nil }.joined()
      let attemptReasoning = decoded.content.compactMap { $0.type == "thinking" ? $0.thinking : nil }.joined()
      let attemptToolCalls = try decoded.content.compactMap(normalizedToolCall)
      let attemptCitations = collectAnthropicCitations(from: decoded.content, baseOffset: baseOffset)
      let attemptWebSearches = collectAnthropicWebSearches(from: decoded.content)

      text += attemptText
      reasoning += attemptReasoning
      for citation in attemptCitations where !citations.contains(citation) {
        citations.append(citation)
      }
      for search in attemptWebSearches {
        Self.upsertWebSearch(search, into: &webSearches)
      }
      allContentBlocks.append(contentsOf: decoded.content)
      accumulatedUsage = Self.addingUsage(accumulatedUsage, decoded.usage?.normalized)
      lastToolCalls = attemptToolCalls

      if decoded.stopReason == "pause_turn",
        attemptToolCalls.isEmpty,
        pauseTurnCount < Self.maxPauseTurnContinuations,
        let raw = try? JSONDecoder.provider.decode([String: JSONValue].self, from: response.data),
        case .array(let rawContentBlocks)? = raw["content"],
        !rawContentBlocks.isEmpty
      {
        Self.appendingPausedAssistantBlocks(rawContentBlocks, to: &body)
        pauseTurnCount += 1
        continue
      }
      break
    }

    let hasVisibleText = !text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    let hasReasoning = !reasoning.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    if lastStopReason == "refusal", !hasVisibleText, lastToolCalls.isEmpty {
      throw ProviderError.provider(
        status: lastStatusCode,
        message: Self.refusalMessage(stopDetails: lastStopDetails)
      )
    }
    if lastStopReason == "pause_turn", !hasVisibleText, !hasReasoning, lastToolCalls.isEmpty {
      throw ProviderError.provider(
        status: lastStatusCode,
        message: "Anthropic paused the response before generating an answer."
      )
    }
    guard hasVisibleText || hasReasoning || !lastToolCalls.isEmpty else {
      throw ProviderError.emptyOutput
    }

    var normalizedUsage = accumulatedUsage
    let completedSearches = webSearches.filter { $0.status != .failed }.count
    if completedSearches > 0 {
      var resolved = normalizedUsage ?? ProviderUsage()
      if resolved.webSearchCount == nil || (resolved.webSearchCount ?? 0) == 0 {
        resolved.webSearchCount = completedSearches
      }
      resolved.hasUnpricedCharges = true
      normalizedUsage = resolved
    }

    return ProviderResponse(
      id: responseID,
      text: text,
      reasoning: reasoning,
      providerID: definition.id,
      accountID: account.id,
      modelID: modelID,
      finishReason: lastStopReason,
      usage: normalizedUsage,
      toolCalls: lastToolCalls,
      toolContinuation: anthropicContinuation(
        content: allContentBlocks,
        hasToolCalls: !lastToolCalls.isEmpty
      ),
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
          let validated = try validateRequest(request, account: account)
          let url = try endpoint(for: account, path: definition.chatCompletionsPath)
          var body = try requestBody(validated, streaming: true)

          var text = ""
          var reasoning = ""
          var accumulatedUsage: ProviderUsage?
          var responseID: String?
          var modelID = validated.model
          var finishReason: String?
          var stopDetails: AnthropicStopDetails?
          var citations: [ChatCitation] = []
          var webSearches: [ChatWebSearchActivity] = []
          var allThinkingBlocks: [AnthropicThinkingAccumulator] = []
          var lastToolCalls: [ChatToolCall] = []
          var pauseTurnCount = 0

          while true {
            try Task.checkCancellation()
            var urlRequest = try makeRequest(url: url, method: "POST", account: account, streaming: true)
            urlRequest.httpBody = try JSONEncoder.providerEncoder.encode(JSONValue.object(body))
            let stream = try await transport.stream(for: urlRequest)
            guard (200..<300).contains(stream.statusCode) else {
              var data = Data()
              for try await chunk in stream.chunks { data.append(chunk) }
              throw mapHTTPError(status: stream.statusCode, headers: stream.headers, data: data)
            }

            var decoder = SSEDecoder()
            var attemptRawUsage: AnthropicUsage?
            var attemptFinishReason: String?
            var attemptStopDetails: AnthropicStopDetails?
            var completed = false
            var toolFragments: [Int: AnthropicToolAccumulator] = [:]
            var thinkingFragments: [Int: AnthropicThinkingAccumulator] = [:]
            var serverSearchFragments: [Int: AnthropicServerSearchAccumulator] = [:]
            var blockAccumulators: [Int: AnthropicPausedBlockAccumulator] = [:]

            for try await chunk in stream.chunks {
              try Task.checkCancellation()
              for event in try decoder.append(chunk) {
                try process(
                  event,
                  continuation: continuation,
                  text: &text,
                  reasoning: &reasoning,
                  priorUsage: accumulatedUsage,
                  rawUsage: &attemptRawUsage,
                  responseID: &responseID,
                  modelID: &modelID,
                  finishReason: &attemptFinishReason,
                  stopDetails: &attemptStopDetails,
                  completed: &completed,
                  toolFragments: &toolFragments,
                  thinkingFragments: &thinkingFragments,
                  serverSearchFragments: &serverSearchFragments,
                  blockAccumulators: &blockAccumulators,
                  citations: &citations,
                  webSearches: &webSearches
                )
              }
            }
            for event in try decoder.finish() {
              try process(
                event,
                continuation: continuation,
                text: &text,
                reasoning: &reasoning,
                priorUsage: accumulatedUsage,
                rawUsage: &attemptRawUsage,
                responseID: &responseID,
                modelID: &modelID,
                finishReason: &attemptFinishReason,
                stopDetails: &attemptStopDetails,
                completed: &completed,
                toolFragments: &toolFragments,
                thinkingFragments: &thinkingFragments,
                serverSearchFragments: &serverSearchFragments,
                blockAccumulators: &blockAccumulators,
                citations: &citations,
                webSearches: &webSearches
              )
            }

            guard completed else { throw ProviderError.prematureStreamEnd }
            finishReason = attemptFinishReason
            stopDetails = attemptStopDetails
            accumulatedUsage = Self.addingUsage(accumulatedUsage, attemptRawUsage?.normalized)
            allThinkingBlocks.append(
              contentsOf: thinkingFragments.keys.sorted().compactMap { thinkingFragments[$0] }
            )
            lastToolCalls = try normalizedToolCalls(toolFragments)

            let attemptRawBlocks = blockAccumulators.keys.sorted().compactMap {
              blockAccumulators[$0]?.finalizedJSON()
            }
            if attemptFinishReason == "pause_turn",
              lastToolCalls.isEmpty,
              !attemptRawBlocks.isEmpty,
              pauseTurnCount < Self.maxPauseTurnContinuations
            {
              Self.appendingPausedAssistantBlocks(attemptRawBlocks, to: &body)
              pauseTurnCount += 1
              continue
            }
            break
          }

          for index in webSearches.indices where webSearches[index].status == .searching {
            webSearches[index].status = .completed
          }
          let hasVisibleText = !text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
          let hasReasoning = !reasoning.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
          if finishReason == "refusal", !hasVisibleText, lastToolCalls.isEmpty {
            throw ProviderError.midStreamProvider(
              code: "refusal",
              message: Self.refusalMessage(stopDetails: stopDetails)
            )
          }
          if finishReason == "pause_turn", !hasVisibleText, !hasReasoning, lastToolCalls.isEmpty {
            throw ProviderError.midStreamProvider(
              code: "pause_turn",
              message: "Anthropic paused the response before generating an answer."
            )
          }
          guard hasVisibleText || hasReasoning || !lastToolCalls.isEmpty else {
            throw ProviderError.emptyOutput
          }

          var normalizedUsage = accumulatedUsage
          let completedSearches = webSearches.filter { $0.status != .failed }.count
          if completedSearches > 0 {
            var resolved = normalizedUsage ?? ProviderUsage()
            if resolved.webSearchCount == nil || (resolved.webSearchCount ?? 0) == 0 {
              resolved.webSearchCount = completedSearches
            }
            resolved.hasUnpricedCharges = true
            normalizedUsage = resolved
          }

          continuation.yield(
            .completed(
              ProviderResponse(
                id: responseID,
                text: text,
                reasoning: reasoning,
                providerID: definition.id,
                accountID: account.id,
                modelID: modelID,
                finishReason: finishReason,
                usage: normalizedUsage,
                toolCalls: lastToolCalls,
                toolContinuation: anthropicContinuation(
                  thinkingBlocks: allThinkingBlocks,
                  hasToolCalls: !lastToolCalls.isEmpty
                ),
                citations: citations,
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

  private func process(
    _ event: ServerSentEvent,
    continuation: AsyncThrowingStream<ProviderStreamEvent, Error>.Continuation,
    text: inout String,
    reasoning: inout String,
    priorUsage: ProviderUsage?,
    rawUsage: inout AnthropicUsage?,
    responseID: inout String?,
    modelID: inout ModelID,
    finishReason: inout String?,
    stopDetails: inout AnthropicStopDetails?,
    completed: inout Bool,
    toolFragments: inout [Int: AnthropicToolAccumulator],
    thinkingFragments: inout [Int: AnthropicThinkingAccumulator],
    serverSearchFragments: inout [Int: AnthropicServerSearchAccumulator],
    blockAccumulators: inout [Int: AnthropicPausedBlockAccumulator],
    citations: inout [ChatCitation],
    webSearches: inout [ChatWebSearchActivity]
  ) throws {
    guard let payload = event.data.data(using: .utf8) else { throw ProviderError.invalidResponse }
    let decoded: AnthropicStreamEvent
    do {
      decoded = try JSONDecoder.provider.decode(AnthropicStreamEvent.self, from: payload)
    } catch {
      throw ProviderError.invalidResponse
    }

    switch decoded.type {
    case "message_start":
      if let message = decoded.message {
        responseID = message.id ?? responseID
        if let model = message.model { modelID = ModelID(rawValue: model) }
        if let incoming = message.usage {
          let merged = rawUsage?.merging(incoming) ?? incoming
          rawUsage = merged
          if let visibleUsage = Self.addingUsage(priorUsage, merged.normalized) {
            continuation.yield(.usage(visibleUsage))
          }
        }
      }
    case "content_block_start":
      if let index = decoded.index, let block = decoded.contentBlock {
        if let rawEvent = try? JSONDecoder.provider.decode([String: JSONValue].self, from: payload),
          case .object(let rawBlock)? = rawEvent["content_block"]
        {
          blockAccumulators[index] = AnthropicPausedBlockAccumulator(object: rawBlock)
        }
        if block.type == "tool_use" {
          toolFragments[index] = AnthropicToolAccumulator(id: block.id, name: block.name)
        } else if block.type == "server_tool_use", block.name == "web_search" {
          let searchID = block.id ?? "anthropic-web-search-\(index)"
          let initialQuery = Self.queryString(from: block.input)
          serverSearchFragments[index] = AnthropicServerSearchAccumulator(
            id: searchID,
            query: initialQuery
          )
          let activity = ChatWebSearchActivity(
            id: searchID,
            query: initialQuery,
            status: .searching
          )
          Self.upsertWebSearch(activity, into: &webSearches)
          continuation.yield(.webSearchActivity(activity))
        } else if block.type == "web_search_tool_result" {
          let searchID = block.toolUseID ?? webSearches.last(where: { $0.status == .searching })?.id
            ?? "anthropic-web-search-\(index)"
          let (status, resultCount, results) = Self.webSearchResultOutcome(from: block.content)
          let existingQuery = webSearches.first(where: { $0.id == searchID })?.query
          let activity = ChatWebSearchActivity(
            id: searchID,
            query: existingQuery,
            status: status,
            resultCount: resultCount,
            results: results.isEmpty ? nil : results
          )
          Self.upsertWebSearch(activity, into: &webSearches)
          continuation.yield(.webSearchActivity(activity))
        } else if block.type == "thinking" {
          thinkingFragments[index] = AnthropicThinkingAccumulator(
            kind: .thinking,
            thinking: block.thinking ?? "",
            signature: block.signature
          )
        } else if block.type == "redacted_thinking", let redactedData = block.data, !redactedData.isEmpty {
          thinkingFragments[index] = AnthropicThinkingAccumulator(
            kind: .redacted,
            redactedData: redactedData
          )
        }
        for citation in block.citations ?? [] {
          if let normalized = citation.normalizedCitation(endIndex: text.utf16.count),
            !citations.contains(normalized)
          {
            citations.append(normalized)
          }
        }
      }
    case "content_block_delta":
      guard let delta = decoded.delta else { return }
      if delta.type == "text_delta", let value = delta.text, !value.isEmpty {
        text += value
        if let index = decoded.index {
          blockAccumulators[index]?.appendString(value, forKey: "text")
        }
        continuation.yield(.textDelta(value))
      } else if delta.type == "citations_delta" {
        if let index = decoded.index,
          let rawEvent = try? JSONDecoder.provider.decode([String: JSONValue].self, from: payload),
          case .object(let rawDelta)? = rawEvent["delta"],
          let rawCitation = rawDelta["citation"]
        {
          blockAccumulators[index]?.appendCitation(rawCitation)
        }
        if let normalized = delta.citation?.normalizedCitation(endIndex: text.utf16.count),
          !citations.contains(normalized)
        {
          citations.append(normalized)
        }
      } else if delta.type == "thinking_delta", let value = delta.thinking, !value.isEmpty {
        reasoning += value
        if let index = decoded.index {
          var accumulator = thinkingFragments[index] ?? AnthropicThinkingAccumulator()
          accumulator.thinking += value
          thinkingFragments[index] = accumulator
          blockAccumulators[index]?.appendString(value, forKey: "thinking")
        }
        continuation.yield(.reasoningDelta(value))
      } else if delta.type == "signature_delta", let value = delta.signature,
        let index = decoded.index
      {
        var accumulator = thinkingFragments[index] ?? AnthropicThinkingAccumulator()
        accumulator.signature = (accumulator.signature ?? "") + value
        thinkingFragments[index] = accumulator
        blockAccumulators[index]?.appendString(value, forKey: "signature")
      } else if delta.type == "input_json_delta",
        let index = decoded.index,
        let value = delta.partialJSON
      {
        blockAccumulators[index]?.partialJSON += value
        if var searchAcc = serverSearchFragments[index] {
          searchAcc.partialJSON += value
          if let parsed = Self.queryString(fromJSONString: searchAcc.partialJSON) {
            searchAcc.query = parsed
          }
          serverSearchFragments[index] = searchAcc
        } else {
          var accumulator = toolFragments[index] ?? AnthropicToolAccumulator()
          accumulator.arguments += value
          toolFragments[index] = accumulator
        }
      }
    case "message_delta":
      if let stop = decoded.delta?.stopReason { finishReason = stop }
      if let details = decoded.delta?.stopDetails { stopDetails = details }
      if let incoming = decoded.usage {
        let merged = rawUsage?.merging(incoming) ?? incoming
        rawUsage = merged
        if let visibleUsage = Self.addingUsage(priorUsage, merged.normalized) {
          continuation.yield(.usage(visibleUsage))
        }
      }
    case "message_stop":
      completed = true
    case "error":
      let rawMessage = decoded.error?.message?.trimmingCharacters(in: .whitespacesAndNewlines)
      throw ProviderError.midStreamProvider(
        code: decoded.error?.type,
        message: (rawMessage?.isEmpty == false ? rawMessage : nil) ?? "Anthropic stream failed."
      )
    case "content_block_stop":
      if let index = decoded.index, var searchAcc = serverSearchFragments[index] {
        if searchAcc.query == nil,
          let parsed = Self.queryString(fromJSONString: searchAcc.partialJSON)
        {
          searchAcc.query = parsed
          serverSearchFragments[index] = searchAcc
        }
        let existing = webSearches.first(where: { $0.id == searchAcc.id })
        let activity = ChatWebSearchActivity(
          id: searchAcc.id,
          query: searchAcc.query ?? existing?.query,
          status: existing?.status ?? .searching,
          resultCount: existing?.resultCount,
          results: existing?.results
        )
        Self.upsertWebSearch(activity, into: &webSearches)
        continuation.yield(.webSearchActivity(activity))
      }
    case "ping":
      break
    default:
      break
    }
  }

  private func validateRequest(_ request: ProviderRequest, account: ResolvedProviderAccount) throws
    -> ProviderRequest
  {
    let request = try ModelRequestPolicy.prepare(request, kind: definition.capabilityKind)
    let model = request.model.rawValue.trimmingCharacters(in: .whitespacesAndNewlines)
    guard !model.isEmpty else { throw ProviderError.invalidModel }
    guard account.apiKey?.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty == false else {
      throw ProviderError.missingCredential(definition.id)
    }

    var messages: [ProviderMessage] = []
    for message in request.messages {
      let content = message.content.trimmingCharacters(in: .whitespacesAndNewlines)
      let attachments = message.attachments ?? []
      let calls = message.toolCalls ?? []
      let results = message.toolResults ?? []
      guard !content.isEmpty || !attachments.isEmpty || !calls.isEmpty || !results.isEmpty else {
        continue
      }
      if message.role == .system, (!attachments.isEmpty || !calls.isEmpty || !results.isEmpty) {
        throw ProviderError.invalidRequest("Anthropic system messages cannot contain attachments or tools.")
      }
      try validateAttachments(attachments)
      messages.append(
        .init(
          role: message.role,
          content: content,
          reasoning: message.reasoning,
          attachments: attachments.isEmpty ? nil : attachments,
          toolCalls: calls.isEmpty ? nil : calls,
          toolResults: results.isEmpty ? nil : results,
          toolContinuation: message.toolContinuation
        )
      )
    }
    guard messages.contains(where: { $0.role != .system }) else {
      throw ProviderError.invalidMessages
    }
    var result = request
    result.model = ModelID(rawValue: model)
    result.messages = messages
    return result
  }

  private func validateAttachments(_ attachments: [ChatAttachment]) throws {
    guard attachments.count <= 8 else {
      throw ProviderError.invalidRequest("A message can include at most 8 attachments.")
    }
    guard attachments.allSatisfy({ !$0.data.isEmpty && $0.byteCount <= 20 * 1_024 * 1_024 }) else {
      throw ProviderError.invalidRequest("Each attachment must be non-empty and no larger than 20 MB.")
    }
    guard attachments.reduce(0, { $0 + $1.byteCount }) <= 40 * 1_024 * 1_024 else {
      throw ProviderError.invalidRequest("Attachments in one message cannot exceed 40 MB total.")
    }
    if let bad = attachments.first(where: { $0.isImage && $0.byteCount > 5 * 1_024 * 1_024 }) {
      throw ProviderError.invalidRequest("\(bad.filename) exceeds Anthropic's 5 MB image limit.")
    }
    if let bad = attachments.first(where: {
      $0.isImage && !ModelRequestPolicy.supportsImageMIME($0.mimeType, for: .anthropic)
    }) {
      throw ProviderError.invalidRequest("Unsupported Anthropic image type for \(bad.filename).")
    }
    if let bad = attachments.first(where: {
      !$0.isImage && $0.utf8Text == nil && $0.mimeType.lowercased() != "application/pdf"
    }) {
      throw ProviderError.invalidRequest(
        "Anthropic native file input currently supports text files, images, and PDFs. \(bad.filename) must be converted first."
      )
    }
  }

  private static let ephemeralCacheControl: JSONValue = .object(["type": .string("ephemeral")])

  func requestBody(_ request: ProviderRequest, streaming: Bool) throws -> [String: JSONValue] {
    let maxTokens =
      request.options.maxOutputTokens
      ?? Self.defaultMaxTokens(
        reasoning: request.options.reasoning,
        capabilities: request.capabilities
      )
    var messageValues = try request.messages.filter { $0.role != .system }.map(messageValue)
    Self.applyCacheBreakpoint(to: &messageValues)

    var body: [String: JSONValue] = [
      "model": .string(request.model.rawValue),
      "max_tokens": .number(Double(maxTokens)),
      "messages": .array(messageValues),
      "stream": .bool(streaming),
    ]

    var toolObjects: [JSONValue] = []
    if !request.tools.isEmpty {
      let lastToolIndex = request.tools.count - 1
      toolObjects.append(
        contentsOf: request.tools.enumerated().map { index, tool in
          var object: [String: JSONValue] = [
            "name": .string(tool.name),
            "description": .string(tool.description),
            "input_schema": tool.inputSchema,
          ]
          if index == lastToolIndex {
            object["cache_control"] = Self.ephemeralCacheControl
          }
          return .object(object)
        }
      )
    }
    if let webSearch = ModelCapabilityResolver.effectiveWebSearchOptions(
      request.options.webSearch,
      kind: definition.capabilityKind,
      modelID: request.model,
      capabilities: request.capabilities,
      hasActiveClientTools: !request.tools.isEmpty
    ) {
      toolObjects.append(
        .object([
          "type": .string("web_search_20250305"),
          "name": .string("web_search"),
          "max_uses": .number(Double(max(1, webSearch.maxUses ?? 10))),
        ])
      )
    }
    if !toolObjects.isEmpty {
      body["tools"] = .array(toolObjects)
    }

    let system = request.messages
      .filter { $0.role == .system }
      .map(\.content)
      .filter { !$0.isEmpty }
      .joined(separator: "\n\n")
    if !system.isEmpty {
      body["system"] = .array([
        .object([
          "type": .string("text"),
          "text": .string(system),
          "cache_control": Self.ephemeralCacheControl,
        ])
      ])
    }

    if let reasoning = request.options.reasoning {
      if reasoning.enabled == false {
        body["thinking"] = .object(["type": .string("disabled")])
      } else if reasoning.enabled == true || reasoning.effort != nil || reasoning.maxTokens != nil {
        if let budget = reasoning.maxTokens {
          body["thinking"] = .object([
            "type": .string("enabled"), "budget_tokens": .number(Double(budget)),
          ])
        } else {
          body["thinking"] = .object([
            "type": .string("adaptive"),
            "display": .string(reasoning.excludeFromResponse ? "omitted" : "summarized"),
          ])
        }
      }
      if let effort = reasoning.effort {
        let value = effort.rawValue
        body["output_config"] = .object(["effort": .string(value)])
      }
    }
    return body
  }

  /// Places one ephemeral cache breakpoint on the last cacheable content block
  /// in `messages` (skipping `thinking`/`redacted_thinking` and empty text blocks,
  /// which Anthropic rejects for `cache_control`). Combined with optional `system`
  /// and last `tools` breakpoints, total markers stay at <= 3 (limit is 4).
  private static func applyCacheBreakpoint(to messages: inout [JSONValue]) {
    for messageIndex in messages.indices.reversed() {
      guard case .object(var message) = messages[messageIndex] else { continue }
      switch message["content"] {
      case .string(let text)? where !text.isEmpty:
        message["content"] = .array([
          .object([
            "type": .string("text"),
            "text": .string(text),
            "cache_control": ephemeralCacheControl,
          ])
        ])
        messages[messageIndex] = .object(message)
        return
      case .array(var blocks)?:
        for blockIndex in blocks.indices.reversed() {
          guard case .object(var block) = blocks[blockIndex] else { continue }
          guard case .string(let type)? = block["type"] else { continue }
          if type == "thinking" || type == "redacted_thinking" { continue }
          if type == "text" {
            guard case .string(let text)? = block["text"], !text.isEmpty else { continue }
          }
          block["cache_control"] = ephemeralCacheControl
          blocks[blockIndex] = .object(block)
          message["content"] = .array(blocks)
          messages[messageIndex] = .object(message)
          return
        }
      default:
        continue
      }
    }
  }

  private func messageValue(_ message: ProviderMessage) throws -> JSONValue {
    if message.role == .tool {
      let blocks = (message.toolResults ?? []).map { result in
        JSONValue.object([
          "type": .string("tool_result"),
          "tool_use_id": .string(result.callID),
          "content": .string(result.content.compactJSONString()),
          "is_error": .bool(result.isError),
        ])
      }
      return .object(["role": .string("user"), "content": .array(blocks)])
    }

    let role = message.role == .assistant ? "assistant" : "user"
    let attachments = message.attachments ?? []
    let toolCalls = message.toolCalls ?? []
    if attachments.isEmpty && toolCalls.isEmpty {
      return .object(["role": .string(role), "content": .string(message.content)])
    }

    var blocks: [JSONValue] = []
    if message.role == .assistant,
      let continuation = message.toolContinuation,
      continuation.apiFamily == .anthropicMessages,
      case .array(let thinkingBlocks) = continuation.payload
    {
      blocks.append(contentsOf: thinkingBlocks)
    }

    for attachment in attachments {
      if attachment.isImage {
        blocks.append(
          .object([
            "type": .string("image"),
            "source": .object([
              "type": .string("base64"),
              "media_type": .string(attachment.mimeType.lowercased()),
              "data": .string(attachment.data.base64EncodedString()),
            ]),
          ])
        )
      } else if attachment.mimeType.lowercased() == "application/pdf" {
        blocks.append(
          .object([
            "type": .string("document"),
            "source": .object([
              "type": .string("base64"),
              "media_type": .string("application/pdf"),
              "data": .string(attachment.data.base64EncodedString()),
            ]),
          ])
        )
      } else if let text = attachment.utf8Text {
        blocks.append(
          .object([
            "type": .string("text"),
            "text": .string("File: \(attachment.filename)\n\n\(text)"),
          ])
        )
      }
    }
    if !message.content.isEmpty {
      blocks.append(.object(["type": .string("text"), "text": .string(message.content)]))
    }
    for call in toolCalls {
      blocks.append(
        .object([
          "type": .string("tool_use"),
          "id": .string(call.id),
          "name": .string(call.name),
          "input": call.arguments,
        ])
      )
    }
    return .object(["role": .string(role), "content": .array(blocks)])
  }

  private func normalizedToolCall(_ block: AnthropicContentBlock) throws -> ChatToolCall? {
    guard block.type == "tool_use" else { return nil }
    guard let id = block.id, !id.isEmpty,
      let name = block.name, !name.isEmpty
    else {
      throw ProviderError.invalidResponse
    }
    return ChatToolCall(id: id, name: name, arguments: block.input ?? .object([:]))
  }

  private func normalizedToolCalls(
    _ fragments: [Int: AnthropicToolAccumulator]
  ) throws -> [ChatToolCall] {
    try fragments.keys.sorted().map { index in
      guard let fragment = fragments[index],
        let id = fragment.id, !id.isEmpty,
        let name = fragment.name, !name.isEmpty
      else {
        throw ProviderError.invalidResponse
      }
      let raw = fragment.arguments.trimmingCharacters(in: .whitespacesAndNewlines)
      let arguments = raw.isEmpty ? JSONValue.object([:]) : try JSONValue.parseJSONString(raw)
      return ChatToolCall(id: id, name: name, arguments: arguments)
    }
  }

  private func anthropicContinuation(
    content: [AnthropicContentBlock],
    hasToolCalls: Bool
  ) -> ProviderToolContinuation? {
    guard hasToolCalls else { return nil }
    let blocks = content.compactMap { block -> JSONValue? in
      if block.type == "thinking", let signature = block.signature, !signature.isEmpty {
        return .object([
          "type": .string("thinking"),
          "thinking": .string(block.thinking ?? ""),
          "signature": .string(signature),
        ])
      }
      if block.type == "redacted_thinking", let data = block.data, !data.isEmpty {
        return .object([
          "type": .string("redacted_thinking"),
          "data": .string(data),
        ])
      }
      return nil
    }
    guard !blocks.isEmpty else { return nil }
    return ProviderToolContinuation(apiFamily: .anthropicMessages, payload: .array(blocks))
  }

  private func anthropicContinuation(
    thinkingBlocks: [AnthropicThinkingAccumulator],
    hasToolCalls: Bool
  ) -> ProviderToolContinuation? {
    guard hasToolCalls else { return nil }
    let blocks = thinkingBlocks.compactMap { block -> JSONValue? in
      switch block.kind {
      case .thinking:
        guard let signature = block.signature, !signature.isEmpty else { return nil }
        return .object([
          "type": .string("thinking"),
          "thinking": .string(block.thinking),
          "signature": .string(signature),
        ])
      case .redacted:
        guard let data = block.redactedData, !data.isEmpty else { return nil }
        return .object([
          "type": .string("redacted_thinking"),
          "data": .string(data),
        ])
      }
    }
    guard !blocks.isEmpty else { return nil }
    return ProviderToolContinuation(apiFamily: .anthropicMessages, payload: .array(blocks))
  }

  private static func appendingPausedAssistantBlocks(
    _ blocks: [JSONValue],
    to body: inout [String: JSONValue]
  ) {
    guard case .array(var messages)? = body["messages"] else { return }
    if let last = messages.last,
      case .object(var lastObject) = last,
      case .string("assistant")? = lastObject["role"],
      case .array(var existingBlocks)? = lastObject["content"]
    {
      existingBlocks.append(contentsOf: blocks)
      lastObject["content"] = .array(existingBlocks)
      messages[messages.count - 1] = .object(lastObject)
    } else {
      messages.append(
        .object([
          "role": .string("assistant"),
          "content": .array(blocks),
        ])
      )
    }
    body["messages"] = .array(messages)
  }

  private static func addingUsage(
    _ lhs: ProviderUsage?,
    _ rhs: ProviderUsage?
  ) -> ProviderUsage? {
    guard let lhs else { return rhs }
    guard let rhs else { return lhs }
    func add(_ a: Int?, _ b: Int?) -> Int? {
      guard a != nil || b != nil else { return nil }
      return (a ?? 0) + (b ?? 0)
    }
    let hasUnpriced: Bool? =
      (lhs.hasUnpricedCharges == true || rhs.hasUnpricedCharges == true)
      ? true
      : (lhs.hasUnpricedCharges ?? rhs.hasUnpricedCharges)
    return ProviderUsage(
      inputTokens: add(lhs.inputTokens, rhs.inputTokens),
      outputTokens: add(lhs.outputTokens, rhs.outputTokens),
      cachedInputTokens: add(lhs.cachedInputTokens, rhs.cachedInputTokens),
      reasoningTokens: add(lhs.reasoningTokens, rhs.reasoningTokens),
      cacheWriteTokens: add(lhs.cacheWriteTokens, rhs.cacheWriteTokens),
      longCacheWriteTokens: add(lhs.longCacheWriteTokens, rhs.longCacheWriteTokens),
      hasUnpricedCharges: hasUnpriced,
      webSearchCount: add(lhs.webSearchCount, rhs.webSearchCount)
    )
  }

  private func endpoint(for account: ResolvedProviderAccount, path: String) throws -> URL {
    let rawBaseURL = account.baseURLOverride ?? definition.defaultBaseURL
    let baseURL =
      path.hasPrefix("/v1/")
      ? ProviderKind.anthropic.normalizedBaseURL(rawBaseURL)
      : rawBaseURL
    return try ProviderHTTP.endpoint(
      baseURL: baseURL,
      path: path,
      allowsLocalHTTP: definition.allowsLocalHTTP
    )
  }

  private func modelsPageURL(baseEndpoint: URL, afterID: String?) throws -> URL {
    guard var components = URLComponents(url: baseEndpoint, resolvingAgainstBaseURL: false) else {
      throw ProviderError.invalidEndpoint
    }
    var items = components.queryItems ?? []
    if !items.contains(where: { $0.name == "limit" }) {
      items.append(URLQueryItem(name: "limit", value: "1000"))
    }
    if let afterID {
      items.removeAll { $0.name == "after_id" }
      items.append(URLQueryItem(name: "after_id", value: afterID))
    }
    components.queryItems = items
    guard let result = components.url else { throw ProviderError.invalidEndpoint }
    return result
  }

  private func makeRequest(
    url: URL,
    method: String,
    account: ResolvedProviderAccount,
    streaming: Bool
  ) throws -> URLRequest {
    var request = try ProviderHTTP.makeRequest(
      url: url,
      method: method,
      authentication: definition.authentication,
      secret: account.apiKey,
      additionalHeaders: account.additionalHeaders
    )
    request.setValue("2023-06-01", forHTTPHeaderField: "anthropic-version")
    if streaming { request.setValue("text/event-stream", forHTTPHeaderField: "Accept") }
    return request
  }

  private func validate(_ response: ProviderHTTPResponse) throws {
    guard (200..<300).contains(response.statusCode) else {
      throw mapHTTPError(status: response.statusCode, headers: response.headers, data: response.data)
    }
  }

  private func mapHTTPError(status: Int, headers: [String: String], data: Data) -> ProviderError {
    let envelope = try? JSONDecoder.provider.decode(AnthropicErrorEnvelope.self, from: data)
    let fallbackMessage =
      status == 529
      ? "Anthropic is temporarily overloaded. Try again in a moment."
      : HTTPURLResponse.localizedString(forStatusCode: status)
    let rawMessage = envelope?.error?.message?.trimmingCharacters(in: .whitespacesAndNewlines)
    let message = (rawMessage?.isEmpty == false ? rawMessage : nil) ?? fallbackMessage
    let lowered = message.lowercased()
    switch status {
    case 401: return .authenticationFailed
    case 403: return .permissionDenied
    case 404 where lowered.contains("model"): return .modelUnavailable
    case 404: return .invalidEndpoint
    case 429: return .rateLimited(retryAfter: header("Retry-After", headers))
    default:
      if lowered.contains("credit") || lowered.contains("billing") || lowered.contains("quota") {
        return .insufficientCredits
      }
      return .provider(status: status, message: message)
    }
  }

  private func header(_ name: String, _ headers: [String: String]) -> String? {
    headers.first { $0.key.caseInsensitiveCompare(name) == .orderedSame }?.value
  }

  private func mergeModels(seed: [ProviderModel], discovered: [ProviderModel]) -> [ProviderModel] {
    var values = Dictionary(uniqueKeysWithValues: seed.map { ($0.id, $0) })
    for model in discovered {
      if let existing = values[model.id] {
        values[model.id] = model.mergingCapabilities(from: existing)
      } else {
        values[model.id] = model
      }
    }
    return values.values.sorted {
      ProviderModelSortOrder.defaultOrder.areInIncreasingOrder($0, $1)
    }
  }

  private func collectAnthropicCitations(
    from blocks: [AnthropicContentBlock],
    baseOffset: Int = 0
  ) -> [ChatCitation] {
    var citations: [ChatCitation] = []
    var textOffset = baseOffset
    for block in blocks {
      if block.type == "text", let value = block.text {
        textOffset += value.utf16.count
      }
      for wire in block.citations ?? [] {
        if let normalized = wire.normalizedCitation(endIndex: textOffset > 0 ? textOffset : nil),
          !citations.contains(normalized)
        {
          citations.append(normalized)
        }
      }
    }
    return citations
  }

  private func collectAnthropicWebSearches(
    from blocks: [AnthropicContentBlock]
  ) -> [ChatWebSearchActivity] {
    var searches: [ChatWebSearchActivity] = []
    for (index, block) in blocks.enumerated() {
      if block.type == "server_tool_use", block.name == "web_search" {
        let id = block.id ?? "anthropic-web-search-\(index)"
        let query = Self.queryString(from: block.input)
        Self.upsertWebSearch(
          ChatWebSearchActivity(id: id, query: query, status: .completed),
          into: &searches
        )
      } else if block.type == "web_search_tool_result" {
        let id = block.toolUseID ?? searches.last?.id ?? "anthropic-web-search-\(index)"
        let (status, resultCount, results) = Self.webSearchResultOutcome(from: block.content)
        let existingQuery = searches.first(where: { $0.id == id })?.query
        Self.upsertWebSearch(
          ChatWebSearchActivity(
            id: id,
            query: existingQuery,
            status: status,
            resultCount: resultCount,
            results: results.isEmpty ? nil : results
          ),
          into: &searches
        )
      }
    }
    return searches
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

  private static func queryString(from value: JSONValue?) -> String? {
    guard case .object(let dict)? = value,
      case .string(let raw)? = dict["query"]
    else { return nil }
    let trimmed = raw.trimmingCharacters(in: .whitespacesAndNewlines)
    return trimmed.isEmpty ? nil : trimmed
  }

  private static func queryString(fromJSONString raw: String) -> String? {
    let trimmed = raw.trimmingCharacters(in: .whitespacesAndNewlines)
    guard !trimmed.isEmpty, let parsed = try? JSONValue.parseJSONString(trimmed) else { return nil }
    return queryString(from: parsed)
  }

  private static func webSearchResultOutcome(
    from content: JSONValue?
  ) -> (ChatWebSearchStatus, Int?, [ChatWebSearchResult]) {
    switch content {
    case .object(let dict)?:
      if case .string(let type)? = dict["type"], type.contains("error") {
        return (.failed, nil, [])
      }
      return (.completed, nil, [])
    case .array(let items)?:
      var parsed: [ChatWebSearchResult] = []
      var typedCount = 0
      for item in items {
        guard case .object(let dict) = item else { continue }
        let isWebSearchResult: Bool
        if case .string("web_search_result")? = dict["type"] {
          typedCount += 1
          isWebSearchResult = true
        } else {
          isWebSearchResult = dict["type"] == nil
        }
        guard isWebSearchResult, case .string(let rawURL)? = dict["url"] else { continue }
        let title: String? = {
          if case .string(let value)? = dict["title"] { return value }
          return nil
        }()
        parsed.append(ChatWebSearchResult(url: rawURL, title: title))
      }
      let deduplicated = ChatWebSearchActivity.deduplicatedResults(parsed)
      if !deduplicated.isEmpty {
        return (.completed, deduplicated.count, deduplicated)
      }
      return (.completed, typedCount > 0 ? typedCount : items.count, [])
    default:
      return (.completed, nil, [])
    }
  }

  private static func refusalMessage(stopDetails: AnthropicStopDetails?) -> String {
    if let explanation = stopDetails?.explanation?.trimmingCharacters(in: .whitespacesAndNewlines),
      !explanation.isEmpty
    {
      return explanation
    }
    return "Anthropic refused to answer this request."
  }
}

private struct AnthropicServerSearchAccumulator: Sendable {
  var id: String
  var query: String?
  var partialJSON = ""
}

private struct AnthropicPausedBlockAccumulator: Sendable {
  var object: [String: JSONValue]
  var partialJSON = ""

  mutating func appendString(_ value: String, forKey key: String) {
    if case .string(let existing)? = object[key] {
      object[key] = .string(existing + value)
    } else {
      object[key] = .string(value)
    }
  }

  mutating func appendCitation(_ citation: JSONValue) {
    if case .array(var existing)? = object["citations"] {
      existing.append(citation)
      object["citations"] = .array(existing)
    } else {
      object["citations"] = .array([citation])
    }
  }

  func finalizedJSON() -> JSONValue {
    var result = object
    let trimmed = partialJSON.trimmingCharacters(in: .whitespacesAndNewlines)
    if !trimmed.isEmpty, let parsed = try? JSONValue.parseJSONString(trimmed) {
      result["input"] = parsed
    }
    return .object(result)
  }
}

private struct AnthropicToolAccumulator: Sendable {
  var id: String?
  var name: String?
  var arguments = ""
}

private struct AnthropicThinkingAccumulator: Sendable {
  enum Kind: Sendable { case thinking, redacted }
  var kind: Kind = .thinking
  var thinking = ""
  var signature: String?
  var redactedData: String?
}

private struct AnthropicModelsResponse: Decodable {
  var data: [AnthropicModelWire]
  var hasMore: Bool?
  var lastID: String?

  init(from decoder: Decoder) throws {
    let container = try decoder.container(keyedBy: CodingKeys.self)
    data = try container.decodeIfPresent([AnthropicModelWire].self, forKey: .data) ?? []
    hasMore = try container.decodeIfPresent(Bool.self, forKey: .hasMore)
    lastID = try container.decodeIfPresent(String.self, forKey: .lastID)
  }

  enum CodingKeys: String, CodingKey {
    case data
    case hasMore = "has_more"
    case lastID = "last_id"
  }
}

private struct AnthropicModelWire: Decodable {
  var id: String
  var displayName: String?
  var createdAt: String?
  var maxInputTokens: Int?
  var maxTokens: Int?
  var capabilities: AnthropicModelCapabilities?

  enum CodingKeys: String, CodingKey {
    case id, capabilities
    case displayName = "display_name"
    case createdAt = "created_at"
    case maxInputTokens = "max_input_tokens"
    case maxTokens = "max_tokens"
  }
}

private struct AnthropicModelCapabilities: Decodable {
  var imageInput: AnthropicCapability?
  var pdfInput: AnthropicCapability?
  var thinking: AnthropicCapability?

  enum CodingKeys: String, CodingKey {
    case imageInput = "image_input"
    case pdfInput = "pdf_input"
    case thinking
  }
}

private struct AnthropicCapability: Decodable {
  var supported: Bool?
}

private struct AnthropicStopDetails: Decodable, Sendable {
  var type: String?
  var category: String?
  var explanation: String?
}

private struct AnthropicMessageResponse: Decodable {
  var id: String?
  var model: String?
  var content: [AnthropicContentBlock]
  var stopReason: String?
  var stopDetails: AnthropicStopDetails?
  var usage: AnthropicUsage?

  enum CodingKeys: String, CodingKey {
    case id, model, content, usage
    case stopReason = "stop_reason"
    case stopDetails = "stop_details"
  }
}

private struct AnthropicCitationWire: Decodable {
  var type: String?
  var url: String?
  var title: String?
  var citedText: String?

  enum CodingKeys: String, CodingKey {
    case type, url, title
    case citedText = "cited_text"
  }

  func normalizedCitation(endIndex: Int?) -> ChatCitation? {
    guard let url, !url.isEmpty else { return nil }
    return ChatCitation(
      url: url,
      title: title,
      snippet: citedText,
      endIndex: endIndex
    )
  }
}

private struct AnthropicContentBlock: Decodable {
  var type: String
  var text: String?
  var thinking: String?
  var signature: String?
  var data: String?
  var id: String?
  var name: String?
  var input: JSONValue?
  var toolUseID: String?
  var content: JSONValue?
  var citations: [AnthropicCitationWire]?

  enum CodingKeys: String, CodingKey {
    case type, text, thinking, signature, data, id, name, input, content, citations
    case toolUseID = "tool_use_id"
  }
}

private struct AnthropicUsage: Decodable, Sendable {
  var inputTokens: Int?
  var outputTokens: Int?
  var cacheCreationInputTokens: Int?
  var cacheReadInputTokens: Int?
  var cacheCreation: AnthropicCacheCreation?
  var serverToolUse: [String: JSONValue]?
  var outputTokensDetails: AnthropicOutputTokenDetails?

  enum CodingKeys: String, CodingKey {
    case inputTokens = "input_tokens"
    case outputTokens = "output_tokens"
    case cacheCreationInputTokens = "cache_creation_input_tokens"
    case cacheReadInputTokens = "cache_read_input_tokens"
    case cacheCreation = "cache_creation"
    case serverToolUse = "server_tool_use"
    case outputTokensDetails = "output_tokens_details"
  }

  private static func numericValue(_ value: JSONValue?) -> Double? {
    guard case .number(let number)? = value else { return nil }
    return number
  }

  func merging(_ incoming: Self) -> Self {
    var mergedServerToolUse = serverToolUse
    if let incomingTools = incoming.serverToolUse {
      var combined = mergedServerToolUse ?? [:]
      for (key, value) in incomingTools {
        if let existing = Self.numericValue(combined[key]),
          let next = Self.numericValue(value)
        {
          combined[key] = .number(max(existing, next))
        } else if value != .null {
          combined[key] = value
        }
      }
      mergedServerToolUse = combined
    }
    let mergedCacheCreation: AnthropicCacheCreation? = {
      guard cacheCreation != nil || incoming.cacheCreation != nil else { return nil }
      return AnthropicCacheCreation(
        ephemeral5mInputTokens: incoming.cacheCreation?.ephemeral5mInputTokens
          ?? cacheCreation?.ephemeral5mInputTokens,
        ephemeral1hInputTokens: incoming.cacheCreation?.ephemeral1hInputTokens
          ?? cacheCreation?.ephemeral1hInputTokens
      )
    }()
    let mergedOutputDetails: AnthropicOutputTokenDetails? = {
      guard outputTokensDetails != nil || incoming.outputTokensDetails != nil else { return nil }
      return AnthropicOutputTokenDetails(
        thinkingTokens: incoming.outputTokensDetails?.thinkingTokens
          ?? outputTokensDetails?.thinkingTokens
      )
    }()
    return Self(
      inputTokens: incoming.inputTokens ?? inputTokens,
      outputTokens: incoming.outputTokens ?? outputTokens,
      cacheCreationInputTokens: incoming.cacheCreationInputTokens ?? cacheCreationInputTokens,
      cacheReadInputTokens: incoming.cacheReadInputTokens ?? cacheReadInputTokens,
      cacheCreation: mergedCacheCreation,
      serverToolUse: mergedServerToolUse,
      outputTokensDetails: mergedOutputDetails
    )
  }

  var normalized: ProviderUsage {
    let totalInput = (inputTokens ?? 0) + (cacheCreationInputTokens ?? 0) + (cacheReadInputTokens ?? 0)
    let resolvedLongCacheWriteTokens: Int? = {
      if let explicit = cacheCreation?.ephemeral1hInputTokens {
        return explicit
      }
      if let shortWrites = cacheCreation?.ephemeral5mInputTokens,
        let totalWrites = cacheCreationInputTokens,
        shortWrites >= 0,
        shortWrites == totalWrites
      {
        return 0
      }
      return nil
    }()
    let hasServerToolCharges: Bool? = serverToolUse.map { entries in
      entries.values.contains { (Self.numericValue($0) ?? 0) > 0 }
    }
    let webSearchRequests: Int? = Self.numericValue(serverToolUse?["web_search_requests"])
      .map { Int($0) }
      .flatMap { $0 > 0 ? $0 : nil }
    return ProviderUsage(
      inputTokens: inputTokens == nil ? nil : totalInput,
      outputTokens: outputTokens,
      cachedInputTokens: cacheReadInputTokens ?? (inputTokens == nil ? nil : 0),
      reasoningTokens: outputTokensDetails?.thinkingTokens,
      cacheWriteTokens: cacheCreationInputTokens ?? (inputTokens == nil ? nil : 0),
      longCacheWriteTokens: resolvedLongCacheWriteTokens,
      hasUnpricedCharges: hasServerToolCharges,
      webSearchCount: webSearchRequests
    )
  }
}

private struct AnthropicCacheCreation: Decodable, Sendable {
  var ephemeral5mInputTokens: Int?
  var ephemeral1hInputTokens: Int?
  enum CodingKeys: String, CodingKey {
    case ephemeral5mInputTokens = "ephemeral_5m_input_tokens"
    case ephemeral1hInputTokens = "ephemeral_1h_input_tokens"
  }
}

private struct AnthropicOutputTokenDetails: Decodable, Sendable {
  var thinkingTokens: Int?
  enum CodingKeys: String, CodingKey { case thinkingTokens = "thinking_tokens" }
}

private struct AnthropicStreamEvent: Decodable {
  var type: String
  var index: Int?
  var message: AnthropicStreamMessage?
  var contentBlock: AnthropicContentBlock?
  var delta: AnthropicStreamDelta?
  var usage: AnthropicUsage?
  var error: AnthropicAPIError?

  enum CodingKeys: String, CodingKey {
    case type, index, message, delta, usage, error
    case contentBlock = "content_block"
  }
}

private struct AnthropicStreamMessage: Decodable {
  var id: String?
  var model: String?
  var usage: AnthropicUsage?
}

private struct AnthropicStreamDelta: Decodable {
  var type: String?
  var text: String?
  var thinking: String?
  var signature: String?
  var partialJSON: String?
  var stopReason: String?
  var stopDetails: AnthropicStopDetails?
  var citation: AnthropicCitationWire?

  enum CodingKeys: String, CodingKey {
    case type, text, thinking, signature, citation
    case partialJSON = "partial_json"
    case stopReason = "stop_reason"
    case stopDetails = "stop_details"
  }
}

private struct AnthropicAPIError: Decodable {
  var type: String?
  var message: String?
}

private struct AnthropicErrorEnvelope: Decodable {
  var error: AnthropicAPIError?
}
