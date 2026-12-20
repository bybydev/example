import Foundation

#if canImport(FoundationNetworking)
  import FoundationNetworking
#endif

/// Native OpenAI Responses API adapter.
///
/// BYOKchat deliberately manages conversation history locally and sends
/// `store: false`. OpenAI reasoning/output items are therefore round-tripped
/// through `ProviderToolContinuation` so stateless tool turns and later turns
/// can replay the opaque provider state without interpreting it.
public struct OpenAIResponsesAdapter: ProviderAdapter, Sendable {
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

  private var isFirstPartyOpenAI: Bool {
    definition.capabilityKind == .openai
  }

  public func testConnection(account: ResolvedProviderAccount, model: ModelID) async throws {
    let control = ModelCapabilityResolver.reasoningControl(
      kind: definition.capabilityKind, modelID: model
    )
    let probeReasoning: ReasoningOptions?
    let probeMaxTokens: Int
    if control.allowsOff {
      probeReasoning = .init(enabled: false)
      probeMaxTokens = 256
    } else if control.kind == .efforts, let lowest = control.efforts.first {
      probeReasoning = .init(enabled: true, effort: lowest, excludeFromResponse: true)
      probeMaxTokens = 1_024
    } else if control.kind == .unsupported {
      probeReasoning = nil
      probeMaxTokens = 256
    } else {
      // Fixed-reasoning or unknown future models may reason by default.
      probeReasoning = nil
      probeMaxTokens = 1_024
    }

    _ = try await generate(
      request: ProviderRequest(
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

  public func listModels(account: ResolvedProviderAccount) async throws -> [ProviderModel] {
    // OpenAI's /models payload is compatible with the generic model-list envelope,
    // but it also contains embedding, image, audio, transcription, and realtime
    // models that cannot be used as normal chat targets.
    let models = try await OpenAICompatibleAdapter(definition: definition, transport: transport)
      .listModels(account: account)
    guard isFirstPartyOpenAI else {
      return models
    }
    let seedIDs = Set(definition.seedModels.map(\.id))
    return models.compactMap { model in
      guard seedIDs.contains(model.id) || isResponsesChatModelID(model.id.rawValue) else {
        return nil
      }
      return enrichDiscoveredModel(model)
    }
  }

  public func generate(request: ProviderRequest, account: ResolvedProviderAccount) async throws
    -> ProviderResponse
  {
    let validated = try validateRequest(request, account: account)
    let baseURL = account.kind.normalizedBaseURL(
      account.baseURLOverride ?? definition.defaultBaseURL)
    let url = try ProviderHTTP.endpoint(
      baseURL: baseURL,
      path: definition.chatCompletionsPath,
      allowsLocalHTTP: definition.allowsLocalHTTP
    )
    var urlRequest = try compatibility.makeRequest(
      url: url, method: "POST", account: account, acceptsEventStream: false)
    urlRequest.httpBody = try JSONEncoder.providerEncoder.encode(
      JSONValue.object(try requestBody(validated, streaming: false))
    )

    let response = try await transport.data(for: urlRequest)
    try compatibility.validate(response)
    let root = try decodeJSON(response.data)
    return try parseResponse(
      root,
      account: account,
      fallbackModel: validated.model,
      headers: response.headers
    )
  }

  public func stream(request: ProviderRequest, account: ResolvedProviderAccount)
    -> AsyncThrowingStream<ProviderStreamEvent, Error>
  {
    AsyncThrowingStream { continuation in
      let task = Task { @Sendable in
        do {
          let validated = try validateRequest(request, account: account)
          let url = try ProviderHTTP.endpoint(
            baseURL: account.baseURLOverride ?? definition.defaultBaseURL,
            path: definition.chatCompletionsPath,
            allowsLocalHTTP: definition.allowsLocalHTTP
          )
          var urlRequest = try compatibility.makeRequest(
            url: url, method: "POST", account: account, acceptsEventStream: true)
          urlRequest.httpBody = try JSONEncoder.providerEncoder.encode(
            JSONValue.object(try requestBody(validated, streaming: true))
          )

          let stream = try await transport.stream(for: urlRequest)
          guard (200..<300).contains(stream.statusCode) else {
            var data = Data()
            for try await chunk in stream.chunks { data.append(chunk) }
            throw compatibility.mapHTTPError(
              status: stream.statusCode, headers: stream.headers, data: data)
          }

          var decoder = SSEDecoder()
          var visibleText = ""
          var reasoningSummary = ""
          var finalResponse: ProviderResponse?

          for try await chunk in stream.chunks {
            try Task.checkCancellation()
            for event in try decoder.append(chunk) {
              try processStreamEvent(
                event,
                account: account,
                fallbackModel: validated.model,
                headers: stream.headers,
                continuation: continuation,
                visibleText: &visibleText,
                reasoningSummary: &reasoningSummary,
                finalResponse: &finalResponse
              )
            }
          }
          for event in try decoder.finish() {
            try processStreamEvent(
              event,
              account: account,
              fallbackModel: validated.model,
              headers: stream.headers,
              continuation: continuation,
              visibleText: &visibleText,
              reasoningSummary: &reasoningSummary,
              finalResponse: &finalResponse
            )
          }

          guard var response = finalResponse else {
            throw ProviderError.prematureStreamEnd
          }
          if !visibleText.isEmpty { response.text = visibleText }
          if !reasoningSummary.isEmpty { response.reasoning = reasoningSummary }
          guard
            !response.text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
              || !response.reasoning.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
              || !response.toolCalls.isEmpty
          else {
            throw ProviderError.emptyOutput
          }
          continuation.yield(.completed(response))
          continuation.finish()
        } catch {
          continuation.finish(throwing: error)
        }
      }
      continuation.onTermination = { @Sendable _ in task.cancel() }
    }
  }

  private var compatibility: OpenAICompatibleAdapter {
    OpenAICompatibleAdapter(definition: definition, transport: transport)
  }

  private func isResponsesChatModelID(_ modelID: String) -> Bool {
    let value = modelID.lowercased()
    let excludedFragments = [
      "realtime", "transcribe", "tts", "embedding", "moderation", "image", "audio",
      "whisper", "dall-e", "sora", "instruct", "search-preview", "search-api", "deep-research",
    ]
    if excludedFragments.contains(where: { fragment in value.contains(fragment) }) { return false }

    return value.hasPrefix("gpt-")
      || value.hasPrefix("chatgpt-")
      || value.hasPrefix("o1")
      || value.hasPrefix("o3")
      || value.hasPrefix("o4")
      || value.hasPrefix("codex-")
  }

  private func enrichDiscoveredModel(_ model: ProviderModel) -> ProviderModel {
    var result = model
    if let seed = definition.seedModels.first(where: { $0.id == model.id }) {
      result = result.mergingCapabilities(from: seed)
      if result.displayName == result.id.rawValue { result.displayName = seed.displayName }
    }

    result.supportedParameters.insert("max_output_tokens")
    result.supportedParameters.insert("tools")
    if modelSupportsReasoning(model.id.rawValue) {
      result.supportedParameters.insert("reasoning")
    } else {
      result.supportedParameters.insert("temperature")
      result.supportedParameters.insert("top_p")
    }
    return result
  }

  // MARK: - Request mapping

  private func validateRequest(
    _ request: ProviderRequest,
    account: ResolvedProviderAccount
  ) throws -> ProviderRequest {
    let request = try ModelRequestPolicy.prepare(request, kind: definition.capabilityKind)
    let model = request.model.rawValue.trimmingCharacters(in: .whitespacesAndNewlines)
    guard !model.isEmpty else { throw ProviderError.invalidModel }
    if definition.requiresCredential {
      guard let key = account.apiKey?.trimmingCharacters(in: .whitespacesAndNewlines), !key.isEmpty
      else {
        throw ProviderError.missingCredential(definition.id)
      }
    }

    var messages: [ProviderMessage] = []
    messages.reserveCapacity(request.messages.count)
    for message in request.messages {
      let content = message.content.trimmingCharacters(in: .whitespacesAndNewlines)
      let attachments = message.attachments ?? []
      let toolCalls = message.toolCalls ?? []
      let toolResults = message.toolResults ?? []
      let continuation = message.toolContinuation
      guard
        !content.isEmpty || !attachments.isEmpty || !toolCalls.isEmpty || !toolResults.isEmpty
          || continuation != nil
      else { continue }
      try validateAttachments(attachments)
      messages.append(
        ProviderMessage(
          role: message.role,
          content: content,
          reasoning: message.reasoning,
          attachments: attachments.isEmpty ? nil : attachments,
          toolCalls: toolCalls.isEmpty ? nil : toolCalls,
          toolResults: toolResults.isEmpty ? nil : toolResults,
          toolContinuation: continuation
        )
      )
    }
    guard !messages.isEmpty else { throw ProviderError.invalidMessages }

    var toolNames: Set<String> = []
    for tool in request.tools {
      let name = tool.name.trimmingCharacters(in: .whitespacesAndNewlines)
      guard !name.isEmpty else {
        throw ProviderError.invalidRequest("Tool name cannot be empty.")
      }
      guard toolNames.insert(name).inserted else {
        throw ProviderError.invalidRequest("Duplicate tool name: \(name)")
      }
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
      throw ProviderError.invalidRequest(
        "Each attachment must be non-empty and no larger than 20 MB."
      )
    }
    guard attachments.reduce(0, { $0 + $1.byteCount }) <= 40 * 1_024 * 1_024 else {
      throw ProviderError.invalidRequest("Attachments in one message cannot exceed 40 MB total.")
    }
    if let unsupported = attachments.first(where: {
      $0.isImage && !ModelRequestPolicy.supportsImageMIME($0.mimeType, for: definition.capabilityKind)
    }) {
      throw ProviderError.invalidRequest(
        "Unsupported image type for \(unsupported.filename). Use PNG, JPEG, WebP, or GIF."
      )
    }
  }

  private func requestBody(_ request: ProviderRequest, streaming: Bool) throws
    -> [String: JSONValue]
  {
    var input: [JSONValue] = []
    for message in request.messages {
      input.append(contentsOf: try inputValues(for: message))
    }

    var body: [String: JSONValue] = [
      "model": .string(request.model.rawValue),
      "input": .array(input),
      "store": .bool(false),
      "stream": .bool(streaming),
    ]
    var includeItems: [JSONValue] = []
    if isFirstPartyOpenAI && modelSupportsReasoning(request.model.rawValue) {
      // Required to replay reasoning items when BYOKchat manages history locally.
      includeItems.append(.string("reasoning.encrypted_content"))
    }

    var tools = request.tools.map(toolValue)
    if isFirstPartyOpenAI,
      ModelCapabilityResolver.effectiveWebSearchOptions(
        request.options.webSearch,
        kind: definition.capabilityKind,
        modelID: request.model,
        capabilities: request.capabilities,
        hasActiveClientTools: !request.tools.isEmpty
      ) != nil
    {
      tools.append(.object(["type": .string("web_search")]))
      includeItems.append(.string("web_search_call.action.sources"))
    }
    if !includeItems.isEmpty {
      body["include"] = .array(includeItems)
    }
    if !tools.isEmpty {
      body["tools"] = .array(tools)
    }
    if let maxOutputTokens = request.options.maxOutputTokens {
      body["max_output_tokens"] = .number(Double(maxOutputTokens))
    }
    if isFirstPartyOpenAI,
      let cacheKey = request.promptCacheKey?.trimmingCharacters(in: .whitespacesAndNewlines),
      !cacheKey.isEmpty
    {
      body["prompt_cache_key"] = .string(String(cacheKey.prefix(64)))
    }

    let reasoning = reasoningValue(request.options.reasoning, control: request.capabilities?.reasoning
      ?? ModelCapabilityResolver.reasoningControl(
        kind: definition.capabilityKind, modelID: request.model
      ))
    if let reasoning { body["reasoning"] = reasoning }

    if supportsSamplingControls(model: request.model.rawValue, reasoning: reasoning) {
      if let value = request.options.temperature { body["temperature"] = .number(value) }
      if let value = request.options.topP { body["top_p"] = .number(value) }
    }
    return body
  }

  private func inputValues(for message: ProviderMessage) throws -> [JSONValue] {
    if message.role == .tool {
      return (message.toolResults ?? []).map { result in
        .object([
          "type": .string("function_call_output"),
          "call_id": .string(result.callID),
          "output": .string(result.content.compactJSONString()),
        ])
      }
    }

    if message.role == .assistant,
      let continuation = message.toolContinuation,
      continuation.apiFamily == .openAIResponses,
      case .array(let values) = continuation.payload
    {
      let replayable = Self.replayableOutputItems(values)
      if !replayable.isEmpty {
        return replayable
      }
    }

    var values: [JSONValue] = []
    var contentParts: [JSONValue] = []
    let textPartType = message.role == .assistant ? "output_text" : "input_text"
    if !message.content.isEmpty {
      contentParts.append(
        .object([
          "type": .string(textPartType),
          "text": .string(message.content),
        ])
      )
    }

    for attachment in message.attachments ?? [] {
      if message.role == .assistant {
        if let text = attachment.utf8Text {
          contentParts.append(.object([
            "type": .string("output_text"),
            "text": .string("File: \(attachment.filename)\n\n\(text)"),
          ]))
        }
        continue
      }
      if attachment.isImage {
        contentParts.append(
          .object([
            "type": .string("input_image"),
            "image_url": .string(attachment.dataURL),
            "detail": .string("auto"),
          ])
        )
      } else if let text = attachment.utf8Text {
        contentParts.append(.object([
          "type": .string("input_text"),
          "text": .string("File: \(attachment.filename)\n\n\(text)"),
        ]))
      } else {
        var fileObject: [String: JSONValue] = [
          "type": .string("input_file"),
          "filename": .string(attachment.filename),
          "file_data": .string(attachment.dataURL),
        ]
        if isFirstPartyOpenAI, attachment.mimeType.lowercased() == "application/pdf" {
          fileObject["detail"] = .string("auto")
        }
        contentParts.append(.object(fileObject))
      }
    }

    if !contentParts.isEmpty {
      values.append(
        .object([
          "type": .string("message"),
          "role": .string(message.role.rawValue),
          "content": .array(contentParts),
        ])
      )
    }

    // Imported/legacy histories may have normalized tool calls without a raw
    // Responses continuation. Reconstruct the minimum valid function-call items.
    if message.role == .assistant {
      for call in message.toolCalls ?? [] {
        values.append(
          .object([
            "type": .string("function_call"),
            "call_id": .string(call.id),
            "name": .string(call.name),
            "arguments": .string(call.arguments.compactJSONString()),
          ])
        )
      }
    }
    return values
  }

  private func toolValue(_ tool: ChatToolDefinition) -> JSONValue {
    .object([
      "type": .string("function"),
      "name": .string(tool.name),
      "description": .string(tool.description),
      "parameters": tool.inputSchema,
      // Provider-neutral MCP schemas are not guaranteed to meet OpenAI strict-mode rules.
      "strict": .bool(false),
    ])
  }

  private func reasoningValue(_ options: ReasoningOptions?, control: ModelReasoningControl) -> JSONValue? {
    guard let options = control.normalize(options) else { return nil }
    var object: [String: JSONValue] = [:]
    if options.enabled == false {
      guard let wire = control.offWireValue else { return nil }
      object["effort"] = .string(wire)
    } else {
      if let effort = options.effort { object["effort"] = .string(effort.rawValue) }
      if !options.excludeFromResponse { object["summary"] = .string("auto") }
    }
    return object.isEmpty ? nil : .object(object)
  }

  private func modelSupportsReasoning(_ model: String) -> Bool {
    guard isFirstPartyOpenAI else { return false }
    let control = ModelCapabilityResolver.reasoningControl(
      kind: definition.capabilityKind, modelID: ModelID(rawValue: model)
    )
    return control.kind != .unknown && control.kind != .unsupported
  }

  private func supportsSamplingControls(model: String, reasoning: JSONValue?) -> Bool {
    guard modelSupportsReasoning(model) else { return true }

    // Reasoning models that support effort `none` (such as GPT-5.1/5.2/5.4/5.5/5.6,
    // GPT-6.1 Terra, and GPT-6 Luna) accept sampling controls only when reasoning
    // is explicitly disabled with effort `none`. Models that reject `none`
    // (GPT-6 Astra/Sol, GPT-6.1/6.2 Sol, GPT-6.2 Astra, O-series, Codex) never
    // reach `effort == "none"`.
    guard case .object(let object)? = reasoning,
      case .string(let effort)? = object["effort"]
    else {
      return false
    }
    return effort == "none"
  }

  // MARK: - Response mapping

  private func parseResponse(
    _ root: JSONValue,
    account: ResolvedProviderAccount,
    fallbackModel: ModelID,
    headers: [String: String],
    isStreaming: Bool = false
  ) throws -> ProviderResponse {
    guard case .object(let object) = root else { throw ProviderError.invalidResponse }

    if case .object(let error)? = object["error"] {
      let defaultMessage = isFirstPartyOpenAI ? "OpenAI returned an error." : "Provider returned an error."
      let message = error["message"]?.stringValue ?? defaultMessage
      if isStreaming {
        throw ProviderError.midStreamProvider(
          code: error["code"]?.stringValue,
          message: message
        )
      }
      throw ProviderError.provider(status: 200, message: message)
    }

    let output = object["output"]?.arrayValue ?? []
    var text = ""
    var reasoning = ""
    var toolCalls: [ChatToolCall] = []
    var citations: [ChatCitation] = []
    var webSearches: [ChatWebSearchActivity] = []

    for item in output {
      guard case .object(let value) = item else { continue }
      switch value["type"]?.stringValue {
      case "message":
        for part in value["content"]?.arrayValue ?? [] {
          guard case .object(let content) = part else { continue }
          switch content["type"]?.stringValue {
          case "output_text":
            let baseOffset = text.utf16.count
            let chunk = content["text"]?.stringValue ?? ""
            text += chunk
            for annotation in content["annotations"]?.arrayValue ?? [] {
              guard case .object(let ann) = annotation,
                ann["type"]?.stringValue == "url_citation",
                let url = ann["url"]?.stringValue,
                !url.isEmpty
              else { continue }
              let startIndex = ann["start_index"]?.intValue.flatMap { raw in
                ChatCitationOffsets.utf16Offset(fromUnicodeScalarOffset: raw, in: chunk)
                  .map { baseOffset + $0 }
              }
              let endIndex = ann["end_index"]?.intValue.flatMap { raw in
                ChatCitationOffsets.utf16Offset(fromUnicodeScalarOffset: raw, in: chunk)
                  .map { baseOffset + $0 }
              }
              citations.append(
                ChatCitation(
                  url: url,
                  title: ann["title"]?.stringValue,
                  snippet: ann["content"]?.stringValue,
                  startIndex: startIndex,
                  endIndex: endIndex
                )
              )
            }
          case "refusal":
            text += content["refusal"]?.stringValue ?? ""
          default:
            break
          }
        }
      case "reasoning":
        var summaryParts: [String] = []
        for part in value["summary"]?.arrayValue ?? [] {
          guard case .object(let summary) = part else { continue }
          if summary["type"]?.stringValue == "summary_text",
            let summaryText = summary["text"]?.stringValue,
            !summaryText.isEmpty
          {
            summaryParts.append(summaryText)
          }
        }
        if !summaryParts.isEmpty {
          let joined = summaryParts.joined(separator: "\n\n")
          if !reasoning.isEmpty { reasoning += "\n\n" }
          reasoning += joined
        }
      case "function_call":
        guard let name = value["name"]?.stringValue, !name.isEmpty,
          let callID = value["call_id"]?.stringValue ?? value["id"]?.stringValue,
          !callID.isEmpty
        else {
          throw ProviderError.invalidResponse
        }
        let rawArguments = (value["arguments"]?.stringValue ?? "")
          .trimmingCharacters(in: .whitespacesAndNewlines)
        let arguments =
          rawArguments.isEmpty
          ? JSONValue.object([:])
          : try JSONValue.parseJSONString(rawArguments)
        toolCalls.append(.init(id: callID, name: name, arguments: arguments))
      case "web_search_call":
        if let activity = Self.webSearchActivity(from: value, fallbackIndex: webSearches.count) {
          webSearches.append(activity)
        }
      default:
        break
      }
    }

    let status = object["status"]?.stringValue
    if status == "failed" || status == "cancelled" {
      let error = object["error"]?.objectValue
      let message = error?["message"]?.stringValue
        ?? "OpenAI response \(status ?? "failed")."
      if isStreaming {
        throw ProviderError.midStreamProvider(
          code: error?["code"]?.stringValue ?? status,
          message: message
        )
      }
      throw ProviderError.provider(status: 200, message: message)
    }

    let incompleteReason = object["incomplete_details"]?.objectValue?["reason"]?.stringValue
    let hasVisibleText = !text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    let hasReasoning = !reasoning.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    if status == "incomplete", !hasVisibleText, toolCalls.isEmpty {
      let message: String
      switch incompleteReason {
      case "content_filter":
        message = "OpenAI blocked this response due to content filtering."
      case "max_output_tokens":
        message =
          "OpenAI reached the maximum output token limit before producing a visible response."
      case let reason?:
        message = "OpenAI response was incomplete (\(reason))."
      case nil:
        message = "OpenAI response was incomplete."
      }
      if isStreaming {
        throw ProviderError.midStreamProvider(
          code: incompleteReason ?? "incomplete",
          message: message
        )
      }
      throw ProviderError.provider(status: 200, message: message)
    }
    guard hasVisibleText || hasReasoning || !toolCalls.isEmpty else {
      throw ProviderError.emptyOutput
    }

    var usage = usageValue(object["usage"])
    let executedSearchCount = webSearches.filter { $0.status != .failed }.count
    if executedSearchCount > 0 {
      var resolvedUsage = usage ?? ProviderUsage()
      resolvedUsage.webSearchCount = executedSearchCount
      resolvedUsage.hasUnpricedCharges = true
      usage = resolvedUsage
    }
    let finishReason: String? = {
      if let incompleteReason { return incompleteReason }
      if !toolCalls.isEmpty { return "tool_calls" }
      if status == "completed" { return "stop" }
      return status
    }()

    var metadata: [String: String] = [:]
    if let requestID = compatibility.header("x-request-id", headers) {
      metadata["requestID"] = requestID
    }
    if let responseID = object["id"]?.stringValue { metadata["responseID"] = responseID }
    if let tier = object["service_tier"]?.stringValue, !["default", "standard", "auto"].contains(tier) {
      metadata[ChatBilling.unsupportedContextKey] = "service tier: " + tier
    }

    let replayableOutput = Self.replayableOutputItems(output)
    let providerContinuation: ProviderToolContinuation? = replayableOutput.isEmpty
      ? nil
      : .init(apiFamily: .openAIResponses, payload: .array(replayableOutput))

    return ProviderResponse(
      id: object["id"]?.stringValue,
      text: text,
      reasoning: reasoning,
      providerID: definition.id,
      accountID: account.id,
      modelID: ModelID(rawValue: object["model"]?.stringValue ?? fallbackModel.rawValue),
      finishReason: finishReason,
      usage: usage,
      metadata: metadata,
      toolCalls: toolCalls,
      toolContinuation: providerContinuation,
      citations: citations,
      webSearches: webSearches
    )
  }

  private static func webSearchActivity(
    from object: [String: JSONValue],
    fallbackIndex: Int
  ) -> ChatWebSearchActivity? {
    let rawID = object["id"]?.stringValue?.trimmingCharacters(in: .whitespacesAndNewlines)
    let id = (rawID?.isEmpty == false ? rawID : nil) ?? "openai-web-search-\(fallbackIndex)"
    let action = object["action"]?.objectValue
    let actionType = action?["type"]?.stringValue?.lowercased()
    let actionKind: ChatWebSearchActionKind? = switch actionType {
    case "open_page": .openPage
    case "find_in_page": .findInPage
    case "search": .search
    default: nil
    }
    let actionURL = action?["url"]?.stringValue?.trimmingCharacters(in: .whitespacesAndNewlines)
    let normalizedActionURL = actionURL?.isEmpty == false ? actionURL : nil

    let query: String? = {
      switch actionKind {
      case .openPage:
        return normalizedActionURL.flatMap(ChatWebSearchActivity.compactHostLabel(for:))
      case .findInPage:
        let pattern = action?["pattern"]?.stringValue?.trimmingCharacters(in: .whitespacesAndNewlines)
        if let pattern, !pattern.isEmpty { return pattern }
        return normalizedActionURL.flatMap(ChatWebSearchActivity.compactHostLabel(for:))
      case .search, .none:
        let direct = (action?["query"]?.stringValue ?? object["query"]?.stringValue)?
          .trimmingCharacters(in: .whitespacesAndNewlines)
        if let direct, !direct.isEmpty { return direct }
        let queries = (action?["queries"]?.arrayValue ?? []).compactMap {
          let trimmed = $0.stringValue?.trimmingCharacters(in: .whitespacesAndNewlines)
          return trimmed?.isEmpty == false ? trimmed : nil
        }
        if !queries.isEmpty { return queries.joined(separator: ", ") }
        return nil
      }
    }()

    let rawStatus = object["status"]?.stringValue?.lowercased()
    let status: ChatWebSearchStatus = switch rawStatus {
    case "failed", "incomplete": .failed
    case "in_progress", "searching": .searching
    default: .completed
    }
    let rawSources = action?["sources"]?.arrayValue ?? object["sources"]?.arrayValue ?? []
    var parsedResults = rawSources.compactMap { item -> ChatWebSearchResult? in
      guard let dict = item.objectValue,
        let url = dict["url"]?.stringValue?.trimmingCharacters(in: .whitespacesAndNewlines),
        !url.isEmpty
      else { return nil }
      return ChatWebSearchResult(url: url, title: dict["title"]?.stringValue)
    }
    if let normalizedActionURL {
      parsedResults.append(
        ChatWebSearchResult(
          url: normalizedActionURL,
          title: action?["title"]?.stringValue
        )
      )
    }
    let results = ChatWebSearchActivity.deduplicatedResults(parsedResults)
    return ChatWebSearchActivity(
      id: id,
      query: query,
      status: status,
      resultCount: results.isEmpty ? nil : results.count,
      results: results.isEmpty ? nil : results,
      actionKind: actionKind
    )
  }

  private static func replayableOutputItems(_ items: [JSONValue]) -> [JSONValue] {
    // Under `store: false`, OpenAI rejects `reasoning` items that lack
    // `encrypted_content` or are not followed by an output item, as well as
    // server-side `web_search_call` items.
    var sanitized: [JSONValue] = []
    sanitized.reserveCapacity(items.count)
    for item in items {
      if case .object(let obj) = item {
        let itemType = obj["type"]?.stringValue
        if itemType == "web_search_call" {
          continue
        }
        if itemType == "reasoning" {
          guard let encrypted = obj["encrypted_content"]?.stringValue, !encrypted.isEmpty else {
            continue
          }
        }
      }
      sanitized.append(item)
    }
    while let last = sanitized.last,
      case .object(let obj) = last,
      obj["type"]?.stringValue == "reasoning"
    {
      sanitized.removeLast()
    }
    return sanitized
  }

  private func usageValue(_ value: JSONValue?) -> ProviderUsage? {
    guard case .object(let usage)? = value else { return nil }
    let inputDetails = usage["input_tokens_details"]?.objectValue
    let cacheWriteTokens = inputDetails?["cache_write_tokens"]?.intValue
    let cacheWriteDetails = inputDetails?["cache_write_tokens_details"]?.objectValue
    let longCacheWriteTokens: Int? = {
      if let explicit = cacheWriteDetails?["ttl_12h_tokens"]?.intValue {
        return explicit
      }
      if let shortWrites = cacheWriteDetails?["ttl_30m_tokens"]?.intValue,
        let totalWrites = cacheWriteTokens,
        shortWrites >= 0,
        shortWrites == totalWrites
      {
        return 0
      }
      return nil
    }()
    return ProviderUsage(
      inputTokens: usage["input_tokens"]?.intValue,
      outputTokens: usage["output_tokens"]?.intValue,
      cachedInputTokens: inputDetails?["cached_tokens"]?.intValue,
      reasoningTokens: usage["output_tokens_details"]?.objectValue?["reasoning_tokens"]?.intValue,
      cacheWriteTokens: cacheWriteTokens,
      longCacheWriteTokens: longCacheWriteTokens
    )
  }

  private func decodeJSON(_ data: Data) throws -> JSONValue {
    do {
      return try JSONDecoder.provider.decode(JSONValue.self, from: data)
    } catch {
      throw ProviderError.invalidResponse
    }
  }

  // MARK: - Streaming

  private func processStreamEvent(
    _ event: ServerSentEvent,
    account: ResolvedProviderAccount,
    fallbackModel: ModelID,
    headers: [String: String],
    continuation: AsyncThrowingStream<ProviderStreamEvent, Error>.Continuation,
    visibleText: inout String,
    reasoningSummary: inout String,
    finalResponse: inout ProviderResponse?
  ) throws {
    guard !event.data.isEmpty, event.data != "[DONE]",
      let data = event.data.data(using: .utf8)
    else { return }
    let root = try decodeJSON(data)
    guard case .object(let object) = root else { throw ProviderError.invalidResponse }
    let type = object["type"]?.stringValue ?? event.event

    switch type {
    case "response.output_text.delta", "response.refusal.delta":
      if let delta = object["delta"]?.stringValue, !delta.isEmpty {
        visibleText += delta
        continuation.yield(.textDelta(delta))
      }
    case "response.reasoning_summary_part.added":
      if !reasoningSummary.isEmpty {
        reasoningSummary += "\n\n"
        continuation.yield(.reasoningDelta("\n\n"))
      }
    case "response.reasoning_summary_text.delta":
      if let delta = object["delta"]?.stringValue, !delta.isEmpty {
        reasoningSummary += delta
        continuation.yield(.reasoningDelta(delta))
      }
    case "response.output_item.added":
      if let item = object["item"]?.objectValue, item["type"]?.stringValue == "web_search_call",
        let activity = Self.webSearchActivity(from: item, fallbackIndex: 0)
      {
        var live = activity
        if live.status == .completed { live.status = .searching }
        continuation.yield(.webSearchActivity(live))
      }
    case "response.web_search_call.in_progress", "response.web_search_call.searching":
      let id = object["item_id"]?.stringValue ?? object["id"]?.stringValue ?? "openai-web-search-live"
      let rawQuery = object["query"]?.stringValue?.trimmingCharacters(in: .whitespacesAndNewlines)
      continuation.yield(
        .webSearchActivity(
          ChatWebSearchActivity(
            id: id,
            query: rawQuery?.isEmpty == false ? rawQuery : nil,
            status: .searching
          )
        )
      )
    case "response.web_search_call.completed":
      let id = object["item_id"]?.stringValue ?? object["id"]?.stringValue ?? "openai-web-search-live"
      let rawQuery = object["query"]?.stringValue?.trimmingCharacters(in: .whitespacesAndNewlines)
      continuation.yield(
        .webSearchActivity(
          ChatWebSearchActivity(
            id: id,
            query: rawQuery?.isEmpty == false ? rawQuery : nil,
            status: .completed
          )
        )
      )
    case "response.output_item.done":
      if let item = object["item"]?.objectValue, item["type"]?.stringValue == "web_search_call",
        let activity = Self.webSearchActivity(from: item, fallbackIndex: 0)
      {
        continuation.yield(.webSearchActivity(activity))
      }
    case "response.completed", "response.incomplete":
      guard let responseObject = object["response"] else {
        throw ProviderError.invalidResponse
      }
      let parsed = try parseResponse(
        responseObject,
        account: account,
        fallbackModel: fallbackModel,
        headers: headers,
        isStreaming: true
      )
      if let usage = parsed.usage { continuation.yield(.usage(usage)) }
      finalResponse = parsed
    case "response.failed":
      let response = object["response"]?.objectValue
      let error = response?["error"]?.objectValue
      throw ProviderError.midStreamProvider(
        code: error?["code"]?.stringValue,
        message: error?["message"]?.stringValue ?? "OpenAI response failed."
      )
    case "response.cancelled":
      let response = object["response"]?.objectValue
      let error = response?["error"]?.objectValue
      throw ProviderError.midStreamProvider(
        code: error?["code"]?.stringValue ?? "cancelled",
        message: error?["message"]?.stringValue ?? "OpenAI response was cancelled."
      )
    case "error":
      let error = object["error"]?.objectValue ?? object
      throw ProviderError.midStreamProvider(
        code: error["code"]?.stringValue,
        message: error["message"]?.stringValue ?? "OpenAI stream failed."
      )
    default:
      break
    }
  }
}

private extension JSONValue {
  var stringValue: String? {
    guard case .string(let value) = self else { return nil }
    return value
  }

  var arrayValue: [JSONValue]? {
    guard case .array(let value) = self else { return nil }
    return value
  }

  var intValue: Int? {
    guard case .number(let value) = self else { return nil }
    return Int(value)
  }
}
