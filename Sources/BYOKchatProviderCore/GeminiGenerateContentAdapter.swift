import Foundation

#if canImport(FoundationNetworking)
  import FoundationNetworking
#endif

public struct GeminiGenerateContentAdapter: ProviderAdapter, Sendable {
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
    let normalizedID = model.rawValue
      .replacingOccurrences(of: "models/", with: "")
      .trimmingCharacters(in: .whitespacesAndNewlines)
    let resolvedModel = normalizedID.isEmpty ? model : ModelID(rawValue: normalizedID)
    let capabilities = ModelCapabilityResolver.resolve(
      kind: definition.capabilityKind,
      modelID: resolvedModel
    )
    let control = capabilities.reasoning
    let probeReasoning: ReasoningOptions?
    let preferredMaxTokens: Int
    if control.allowsOff {
      probeReasoning = .init(enabled: false)
      preferredMaxTokens = 64
    } else if control.kind == .efforts, let lowest = control.efforts.first {
      probeReasoning = .init(enabled: true, effort: lowest, excludeFromResponse: true)
      preferredMaxTokens = 1_024
    } else if control.kind == .budget, let budget = control.budget {
      probeReasoning = .init(enabled: true, maxTokens: budget.minimum, excludeFromResponse: true)
      preferredMaxTokens = max(512, budget.minimum + 128)
    } else if control.kind == .unsupported {
      probeReasoning = nil
      preferredMaxTokens = 64
    } else {
      // Unknown or fixed-reasoning future models may think by default.
      probeReasoning = nil
      preferredMaxTokens = 1_024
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

  private static let syntheticCallIDPrefix = "gemini-call-"
  private static let skipThoughtSignatureValidator = "skip_thought_signature_validator"

  public func listModels(account: ResolvedProviderAccount) async throws -> [ProviderModel] {
    guard let path = definition.modelsPath else { return definition.seedModels }
    let baseEndpoint = try ProviderHTTP.endpoint(
      baseURL: account.baseURLOverride ?? definition.defaultBaseURL,
      path: path,
      allowsLocalHTTP: definition.allowsLocalHTTP
    )

    var wires: [GeminiModelWire] = []
    var seenTokens: Set<String> = []
    var pageToken: String?
    let maxPages = 20

    for _ in 0..<maxPages {
      let pageURL = try modelsPageURL(baseEndpoint: baseEndpoint, pageToken: pageToken)
      let request = try makeRequest(url: pageURL, method: "GET", account: account, streaming: false)
      let response = try await transport.data(for: request)
      try validate(response)

      let decoded: GeminiModelsResponse
      do {
        decoded = try JSONDecoder.provider.decode(GeminiModelsResponse.self, from: response.data)
      } catch {
        throw ProviderError.invalidResponse
      }
      wires.append(contentsOf: decoded.models)

      guard let next = decoded.nextPageToken?.trimmingCharacters(in: .whitespacesAndNewlines),
        !next.isEmpty,
        seenTokens.insert(next).inserted
      else {
        break
      }
      pageToken = next
    }

    let seedIDs = Set(definition.seedModels.map(\.id))
    let discovered = wires.compactMap { wire -> ProviderModel? in
      guard wire.supportedGenerationMethods?.contains("generateContent") != false else { return nil }
      let strippedName = wire.name
        .replacingOccurrences(of: "models/", with: "")
        .trimmingCharacters(in: .whitespacesAndNewlines)
      let fallbackBaseID = wire.baseModelID?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
      let id = !strippedName.isEmpty ? strippedName : fallbackBaseID
      guard !id.isEmpty else { return nil }
      guard seedIDs.contains(ModelID(rawValue: id)) || isGeminiChatModelID(id) else { return nil }
      var evidence = ModelCapabilityEvidence()
      evidence.set(.reasoning, supported: wire.thinking, source: .discovery)
      evidence.set(.textInput, supported: true, source: .adapter)
      evidence.set(.textOutput, supported: true, source: .adapter)
      // These are adapter/model-family assumptions, not live modality discovery.
      evidence.set(.imageInput, supported: true, source: .inference)
      evidence.set(.fileInput, supported: true, source: .inference)
      evidence.set(.tools, supported: true, source: .inference)
      if let value = wire.inputTokenLimit, value > 0 { evidence.contextWindowSource = .discovery }
      if let value = wire.outputTokenLimit, value > 0 { evidence.maxOutputTokensSource = .discovery }
      var parameters: Set<String> = ["maxOutputTokens", "tools"]
      if supportsSamplingParameters(id) {
        parameters.formUnion(["temperature", "topP"])
      }
      if wire.thinking == true { parameters.insert("thinkingConfig") }
      let lowerID = id.lowercased()
      let discoveredWindowKind: ProviderContextWindowKind? =
        (lowerID.hasPrefix("gemini-4") || lowerID.hasPrefix("gemini-helium")) ? .combined : nil
      return ProviderModel(
        providerID: definition.id,
        id: ModelID(rawValue: id),
        displayName: wire.displayName ?? id,
        contextWindow: wire.inputTokenLimit.flatMap { $0 > 0 ? $0 : nil },
        contextWindowKind: discoveredWindowKind,
        maxOutputTokens: wire.outputTokenLimit.flatMap { $0 > 0 ? $0 : nil },
        supportedParameters: parameters,
        inputModalities: ["text", "image", "file"],
        outputModalities: ["text"],
        capabilityEvidence: evidence
      )
    }
    return mergeModels(seed: definition.seedModels, discovered: discovered)
  }

  public func generate(request: ProviderRequest, account: ResolvedProviderAccount) async throws
    -> ProviderResponse
  {
    let validated = try validateRequest(request, account: account)
    let url = try generationURL(
      baseURL: account.baseURLOverride ?? definition.defaultBaseURL,
      model: validated.model,
      streaming: false
    )
    var urlRequest = try makeRequest(url: url, method: "POST", account: account, streaming: false)
    urlRequest.httpBody = try JSONEncoder.providerEncoder.encode(
      JSONValue.object(requestBody(validated))
    )
    let response = try await transport.data(for: urlRequest)
    try validate(response)

    let decoded: GeminiGenerateResponse
    do {
      decoded = try JSONDecoder.provider.decode(GeminiGenerateResponse.self, from: response.data)
    } catch {
      throw ProviderError.invalidResponse
    }
    if let error = decoded.error {
      throw ProviderError.provider(
        status: error.code ?? response.statusCode,
        message: error.displayMessage
      )
    }
    if let blocked = promptBlockError(decoded.promptFeedback) {
      throw ProviderError.provider(status: response.statusCode, message: blocked.message)
    }

    let output = try collectOutput(decoded)
    let hasVisibleText = !output.text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    let hasReasoning = !output.reasoning.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    if !hasVisibleText,
      output.toolCalls.isEmpty,
      let candidate = decoded.candidates.first,
      let stopError = candidateStopError(
        finishReason: candidate.finishReason,
        finishMessage: candidate.finishMessage
      )
    {
      throw ProviderError.provider(status: response.statusCode, message: stopError.message)
    }
    guard hasVisibleText || hasReasoning || !output.toolCalls.isEmpty else {
      throw ProviderError.emptyOutput
    }

    var normalizedUsage = decoded.usageMetadata?.normalized
    if !output.webSearches.isEmpty {
      var resolved = normalizedUsage ?? ProviderUsage()
      resolved.webSearchCount = output.webSearches.count
      resolved.hasUnpricedCharges = true
      normalizedUsage = resolved
    }

    return ProviderResponse(
      id: decoded.responseID,
      text: output.text,
      reasoning: output.reasoning,
      providerID: definition.id,
      accountID: account.id,
      modelID: validated.model,
      finishReason: decoded.candidates.first?.finishReason,
      usage: normalizedUsage,
      metadata: decoded.modelVersion.map { ["modelVersion": $0] } ?? [:],
      toolCalls: output.toolCalls,
      toolContinuation: geminiContinuation(
        signatures: output.toolSignatures,
        hasToolCalls: !output.toolCalls.isEmpty
      ),
      citations: output.citations,
      webSearches: output.webSearches
    )
  }

  public func stream(request: ProviderRequest, account: ResolvedProviderAccount)
    -> AsyncThrowingStream<ProviderStreamEvent, Error>
  {
    AsyncThrowingStream { continuation in
      let task = Task { @Sendable in
        do {
          let validated = try validateRequest(request, account: account)
          let url = try generationURL(
            baseURL: account.baseURLOverride ?? definition.defaultBaseURL,
            model: validated.model,
            streaming: true
          )
          var urlRequest = try makeRequest(url: url, method: "POST", account: account, streaming: true)
          urlRequest.httpBody = try JSONEncoder.providerEncoder.encode(
            JSONValue.object(requestBody(validated))
          )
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
          var responseID: String?
          var finishReason: String?
          var finishMessage: String?
          var modelVersion: String?
          var completed = false
          var toolCalls: [ChatToolCall] = []
          var toolSignatures: [String: String] = [:]
          var citations: [ChatCitation] = []
          var webSearches: [ChatWebSearchActivity] = []

          for try await chunk in stream.chunks {
            try Task.checkCancellation()
            for event in try decoder.append(chunk) {
              try process(
                event,
                continuation: continuation,
                text: &text,
                reasoning: &reasoning,
                usage: &usage,
                responseID: &responseID,
                finishReason: &finishReason,
                finishMessage: &finishMessage,
                modelVersion: &modelVersion,
                completed: &completed,
                toolCalls: &toolCalls,
                toolSignatures: &toolSignatures,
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
              usage: &usage,
              responseID: &responseID,
              finishReason: &finishReason,
              finishMessage: &finishMessage,
              modelVersion: &modelVersion,
              completed: &completed,
              toolCalls: &toolCalls,
              toolSignatures: &toolSignatures,
              citations: &citations,
              webSearches: &webSearches
            )
          }

          guard completed else { throw ProviderError.prematureStreamEnd }
          let hasVisibleText = !text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
          let hasReasoning = !reasoning.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
          if !hasVisibleText,
            toolCalls.isEmpty,
            let stopError = candidateStopError(
              finishReason: finishReason,
              finishMessage: finishMessage
            )
          {
            throw ProviderError.midStreamProvider(code: stopError.code, message: stopError.message)
          }
          guard hasVisibleText || hasReasoning || !toolCalls.isEmpty else {
            throw ProviderError.emptyOutput
          }

          if !webSearches.isEmpty {
            var resolved = usage ?? ProviderUsage()
            resolved.webSearchCount = webSearches.count
            resolved.hasUnpricedCharges = true
            usage = resolved
            continuation.yield(.usage(resolved))
          }

          continuation.yield(
            .completed(
              ProviderResponse(
                id: responseID,
                text: text,
                reasoning: reasoning,
                providerID: definition.id,
                accountID: account.id,
                modelID: validated.model,
                finishReason: finishReason,
                usage: usage,
                metadata: modelVersion.map { ["modelVersion": $0] } ?? [:],
                toolCalls: toolCalls,
                toolContinuation: geminiContinuation(
                  signatures: toolSignatures,
                  hasToolCalls: !toolCalls.isEmpty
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
    usage: inout ProviderUsage?,
    responseID: inout String?,
    finishReason: inout String?,
    finishMessage: inout String?,
    modelVersion: inout String?,
    completed: inout Bool,
    toolCalls: inout [ChatToolCall],
    toolSignatures: inout [String: String],
    citations: inout [ChatCitation],
    webSearches: inout [ChatWebSearchActivity]
  ) throws {
    guard let payload = event.data.data(using: .utf8) else { throw ProviderError.invalidResponse }
    let decoded: GeminiGenerateResponse
    do {
      decoded = try JSONDecoder.provider.decode(GeminiGenerateResponse.self, from: payload)
    } catch {
      throw ProviderError.invalidResponse
    }
    if let error = decoded.error {
      throw ProviderError.midStreamProvider(code: error.status, message: error.displayMessage)
    }
    if let blocked = promptBlockError(decoded.promptFeedback) {
      throw ProviderError.midStreamProvider(code: blocked.code, message: blocked.message)
    }

    if let value = decoded.responseID { responseID = value }
    if let value = decoded.modelVersion { modelVersion = value }
    if let incoming = decoded.usageMetadata?.normalized {
      usage = incoming
      continuation.yield(.usage(incoming))
    }

    for part in decoded.candidates.first?.content?.parts ?? [] {
      if let value = part.text, !value.isEmpty {
        if part.thought == true {
          reasoning += value
          continuation.yield(.reasoningDelta(value))
        } else {
          text += value
          continuation.yield(.textDelta(value))
        }
      }
      if let functionCall = part.functionCall {
        let call = try normalizedToolCall(functionCall, index: toolCalls.count)
        if let index = toolCalls.firstIndex(where: { $0.id == call.id }) {
          toolCalls[index] = call
        } else {
          toolCalls.append(call)
        }
        if let signature = part.thoughtSignature, !signature.isEmpty {
          toolSignatures[call.id] = signature
        }
      }
    }
    if let grounding = decoded.candidates.first?.groundingMetadata {
      for citation in extractCitations(from: grounding, in: text) where !citations.contains(citation) {
        citations.append(citation)
      }
      for search in extractWebSearches(from: grounding) {
        if let index = webSearches.firstIndex(where: { $0.id == search.id }) {
          let merged = webSearches[index].merging(search)
          if merged != webSearches[index] {
            webSearches[index] = merged
            continuation.yield(.webSearchActivity(merged))
          }
        } else {
          webSearches.append(search)
          continuation.yield(.webSearchActivity(search))
        }
      }
    }
    if let finish = decoded.candidates.first?.finishReason {
      finishReason = finish
      completed = true
    }
    if let message = decoded.candidates.first?.finishMessage?.trimmingCharacters(
      in: .whitespacesAndNewlines
    ), !message.isEmpty {
      finishMessage = message
    }
  }

  private func validateRequest(_ request: ProviderRequest, account: ResolvedProviderAccount) throws
    -> ProviderRequest
  {
    let request = try ModelRequestPolicy.prepare(request, kind: definition.capabilityKind)
    let model = request.model.rawValue
      .replacingOccurrences(of: "models/", with: "")
      .trimmingCharacters(in: .whitespacesAndNewlines)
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
        throw ProviderError.invalidRequest("Gemini system instructions cannot contain attachments or tools.")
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
  }

  func requestBody(_ request: ProviderRequest) -> [String: JSONValue] {
    let system = request.messages
      .filter { $0.role == .system }
      .map(\.content)
      .filter { !$0.isEmpty }
      .joined(separator: "\n\n")

    let needsThoughtSignature = requiresThoughtSignature(request.model.rawValue)
    var body: [String: JSONValue] = [
      "contents": .array(
        coalescedContents(
          from: request.messages,
          requiresThoughtSignature: needsThoughtSignature
        )
      )
    ]
    if !system.isEmpty {
      body["systemInstruction"] = .object([
        "parts": .array([.object(["text": .string(system)])])
      ])
    }
    var toolsArray: [JSONValue] = []
    if !request.tools.isEmpty {
      toolsArray.append(
        .object([
          "functionDeclarations": .array(request.tools.map { tool in
            .object([
              "name": .string(tool.name),
              "description": .string(tool.description),
              // Preserve JSON Schema keywords such as additionalProperties.
              "parametersJsonSchema": tool.inputSchema,
            ])
          })
        ])
      )
    }
    if ModelCapabilityResolver.effectiveWebSearchOptions(
      request.options.webSearch,
      kind: .gemini,
      modelID: request.model,
      capabilities: request.capabilities,
      hasActiveClientTools: !request.tools.isEmpty
    ) != nil {
      toolsArray.append(.object(["google_search": .object([:])]))
    }
    if !toolsArray.isEmpty {
      body["tools"] = .array(toolsArray)
    }

    var generation: [String: JSONValue] = [:]
    if supportsSamplingParameters(request.model.rawValue) {
      if let value = request.options.temperature { generation["temperature"] = .number(value) }
      if let value = request.options.topP { generation["topP"] = .number(value) }
    }
    if let value = request.options.maxOutputTokens {
      generation["maxOutputTokens"] = .number(Double(value))
    }

    if let reasoning = request.options.reasoning {
      var thinking: [String: JSONValue] = [:]
      if reasoning.enabled != false && !reasoning.excludeFromResponse {
        thinking["includeThoughts"] = .bool(true)
      } else if reasoning.excludeFromResponse {
        thinking["includeThoughts"] = .bool(false)
      }

      if request.capabilities?.reasoning.kind == .efforts {
        if let effort = reasoning.effort {
          thinking["thinkingLevel"] = .string(effort.rawValue)
        }
      } else if reasoning.enabled == false {
        thinking["thinkingBudget"] = .number(0)
      } else if let budget = reasoning.maxTokens {
        thinking["thinkingBudget"] = .number(Double(budget))
      }
      if !thinking.isEmpty { generation["thinkingConfig"] = .object(thinking) }
    }

    if !generation.isEmpty { body["generationConfig"] = .object(generation) }
    return body
  }

  private func coalescedContents(
    from messages: [ProviderMessage],
    requiresThoughtSignature: Bool
  ) -> [JSONValue] {
    var result: [(role: String, parts: [JSONValue])] = []
    for message in messages where message.role != .system {
      let entry = messageEntry(message, requiresThoughtSignature: requiresThoughtSignature)
      guard !entry.parts.isEmpty else { continue }
      if let lastIndex = result.indices.last, result[lastIndex].role == entry.role {
        result[lastIndex].parts.append(contentsOf: entry.parts)
      } else {
        result.append(entry)
      }
    }
    return result.map { entry in
      .object([
        "role": .string(entry.role),
        "parts": .array(entry.parts),
      ])
    }
  }

  private func messageEntry(
    _ message: ProviderMessage,
    requiresThoughtSignature: Bool
  ) -> (role: String, parts: [JSONValue]) {
    if message.role == .tool {
      let parts = (message.toolResults ?? []).map { result -> JSONValue in
        let response: JSONValue
        if result.isError {
          response = .object(["error": result.content])
        } else if case .object = result.content {
          response = result.content
        } else {
          response = .object(["result": result.content])
        }
        var functionResponse: [String: JSONValue] = [
          "name": .string(result.name),
          "response": response,
        ]
        if !result.callID.hasPrefix(Self.syntheticCallIDPrefix) {
          functionResponse["id"] = .string(result.callID)
        }
        return .object(["functionResponse": .object(functionResponse)])
      }
      return ("user", parts)
    }

    let role = message.role == .assistant ? "model" : "user"
    let signatures: [String: JSONValue]
    if message.role == .assistant,
      let continuation = message.toolContinuation,
      continuation.apiFamily == .geminiGenerateContent,
      case .object(let values) = continuation.payload
    {
      signatures = values
    } else {
      signatures = [:]
    }

    var parts: [JSONValue] = []
    for attachment in message.attachments ?? [] {
      if let text = attachment.utf8Text {
        parts.append(
          .object(["text": .string("File: \(attachment.filename)\n\n\(text)")])
        )
      } else {
        parts.append(
          .object([
            "inlineData": .object([
              "mimeType": .string(attachment.mimeType),
              "data": .string(attachment.data.base64EncodedString()),
            ])
          ])
        )
      }
    }
    if !message.content.isEmpty {
      parts.append(.object(["text": .string(message.content)]))
    }
    let calls = message.toolCalls ?? []
    let hasStoredSignature = calls.contains { call in
      if case .string(let signature)? = signatures[call.id], !signature.isEmpty { return true }
      return false
    }
    for (index, call) in calls.enumerated() {
      var functionCall: [String: JSONValue] = [
        "name": .string(call.name),
        "args": call.arguments,
      ]
      if !call.id.hasPrefix(Self.syntheticCallIDPrefix) {
        functionCall["id"] = .string(call.id)
      }
      var part: [String: JSONValue] = [
        "functionCall": .object(functionCall)
      ]
      if case .string(let signature)? = signatures[call.id], !signature.isEmpty {
        part["thoughtSignature"] = .string(signature)
      } else if requiresThoughtSignature, !hasStoredSignature, index == 0 {
        part["thoughtSignature"] = .string(Self.skipThoughtSignatureValidator)
      }
      parts.append(.object(part))
    }
    return (role, parts)
  }

  private func modelsPageURL(baseEndpoint: URL, pageToken: String?) throws -> URL {
    guard var components = URLComponents(url: baseEndpoint, resolvingAgainstBaseURL: false) else {
      throw ProviderError.invalidEndpoint
    }
    var items = components.queryItems ?? []
    if !items.contains(where: { $0.name == "pageSize" }) {
      items.append(URLQueryItem(name: "pageSize", value: "1000"))
    }
    if let pageToken {
      items.removeAll { $0.name == "pageToken" }
      items.append(URLQueryItem(name: "pageToken", value: pageToken))
    }
    components.queryItems = items
    guard let result = components.url else { throw ProviderError.invalidEndpoint }
    return result
  }

  private func generationURL(baseURL: URL, model: ModelID, streaming: Bool) throws -> URL {
    let method = streaming ? "streamGenerateContent" : "generateContent"
    let url = try ProviderHTTP.endpoint(
      baseURL: baseURL,
      path: "/models/\(model.rawValue):\(method)",
      allowsLocalHTTP: definition.allowsLocalHTTP
    )
    guard streaming else { return url }
    guard var components = URLComponents(url: url, resolvingAgainstBaseURL: false) else {
      throw ProviderError.invalidEndpoint
    }
    components.queryItems = [URLQueryItem(name: "alt", value: "sse")]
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
    if streaming { request.setValue("text/event-stream", forHTTPHeaderField: "Accept") }
    return request
  }

  private func validate(_ response: ProviderHTTPResponse) throws {
    guard (200..<300).contains(response.statusCode) else {
      throw mapHTTPError(status: response.statusCode, headers: response.headers, data: response.data)
    }
  }

  private func mapHTTPError(status: Int, headers: [String: String], data: Data) -> ProviderError {
    let envelope = try? JSONDecoder.provider.decode(GeminiErrorEnvelope.self, from: data)
    let apiError = envelope?.error
    let rawMessage = apiError?.message?.trimmingCharacters(in: .whitespacesAndNewlines)
    let message = (rawMessage?.isEmpty == false ? rawMessage : nil)
      ?? HTTPURLResponse.localizedString(forStatusCode: status)
    let lowered = message.lowercased()
    switch status {
    case 401: return .authenticationFailed
    case 400 where apiError?.isInvalidAPIKey == true: return .authenticationFailed
    case 403 where apiError?.isInvalidAPIKey == true: return .authenticationFailed
    case 403: return .permissionDenied
    case 404 where lowered.contains("model"): return .modelUnavailable
    case 404: return .invalidEndpoint
    case 429: return .rateLimited(retryAfter: header("Retry-After", headers))
    default:
      if lowered.contains("quota") || lowered.contains("billing") || lowered.contains("credit") {
        return .insufficientCredits
      }
      return .provider(status: status, message: message)
    }
  }

  private func header(_ name: String, _ headers: [String: String]) -> String? {
    headers.first { $0.key.caseInsensitiveCompare(name) == .orderedSame }?.value
  }

  private func collectOutput(
    _ response: GeminiGenerateResponse
  ) throws -> (
    text: String,
    reasoning: String,
    toolCalls: [ChatToolCall],
    toolSignatures: [String: String],
    citations: [ChatCitation],
    webSearches: [ChatWebSearchActivity]
  ) {
    var text = ""
    var reasoning = ""
    var toolCalls: [ChatToolCall] = []
    var signatures: [String: String] = [:]
    for part in response.candidates.first?.content?.parts ?? [] {
      if let value = part.text {
        if part.thought == true { reasoning += value } else { text += value }
      }
      if let functionCall = part.functionCall {
        let call = try normalizedToolCall(functionCall, index: toolCalls.count)
        toolCalls.append(call)
        if let signature = part.thoughtSignature, !signature.isEmpty {
          signatures[call.id] = signature
        }
      }
    }
    let grounding = response.candidates.first?.groundingMetadata
    let citations = grounding.map { extractCitations(from: $0, in: text) } ?? []
    let webSearches = grounding.map { extractWebSearches(from: $0) } ?? []
    return (text, reasoning, toolCalls, signatures, citations, webSearches)
  }

  private func extractWebSearches(from metadata: GeminiGroundingMetadata) -> [ChatWebSearchActivity] {
    let chunkResults = ChatWebSearchActivity.deduplicatedResults(
      (metadata.groundingChunks ?? []).compactMap { chunk -> ChatWebSearchResult? in
        guard let web = chunk.web,
          let uri = web.uri?.trimmingCharacters(in: .whitespacesAndNewlines),
          !uri.isEmpty
        else { return nil }
        return ChatWebSearchResult(url: uri, title: web.title)
      }
    )

    var queries: [String] = []
    var seenIDs: Set<String> = []
    for rawQuery in metadata.webSearchQueries ?? [] {
      let query = rawQuery.trimmingCharacters(in: .whitespacesAndNewlines)
      guard !query.isEmpty else { continue }
      let id = "gemini-search-\(query.lowercased())"
      if seenIDs.insert(id).inserted {
        queries.append(query)
      }
    }

    if queries.count == 1, let onlyQuery = queries.first {
      return [
        ChatWebSearchActivity(
          id: "gemini-search-\(onlyQuery.lowercased())",
          query: onlyQuery,
          status: .completed,
          resultCount: chunkResults.isEmpty ? nil : chunkResults.count,
          results: chunkResults.isEmpty ? nil : chunkResults
        )
      ]
    }

    if !queries.isEmpty {
      return queries.map { query in
        ChatWebSearchActivity(
          id: "gemini-search-\(query.lowercased())",
          query: query,
          status: .completed
        )
      }
    }

    if !chunkResults.isEmpty {
      return [
        ChatWebSearchActivity(
          id: "gemini-search-grounded",
          query: nil,
          status: .completed,
          resultCount: chunkResults.count,
          results: chunkResults
        )
      ]
    }

    return []
  }

  private func extractCitations(
    from metadata: GeminiGroundingMetadata,
    in text: String
  ) -> [ChatCitation] {
    let chunks = metadata.groundingChunks ?? []
    guard !chunks.isEmpty else { return [] }

    var citations: [ChatCitation] = []
    var supportedChunkIndices = Set<Int>()

    for support in metadata.groundingSupports ?? [] {
      let startIndex = support.segment?.startIndex.flatMap {
        ChatCitationOffsets.utf16Offset(fromUTF8Offset: $0, in: text)
      }
      let endIndex = support.segment?.endIndex.flatMap {
        ChatCitationOffsets.utf16Offset(fromUTF8Offset: $0, in: text)
      }
      let snippet = support.segment?.text
      for chunkIndex in support.groundingChunkIndices ?? [] {
        guard chunkIndex >= 0, chunkIndex < chunks.count,
          let web = chunks[chunkIndex].web,
          let uri = web.uri,
          !uri.isEmpty
        else { continue }
        supportedChunkIndices.insert(chunkIndex)
        let citation = ChatCitation(
          url: uri,
          title: web.title,
          snippet: snippet,
          startIndex: startIndex,
          endIndex: endIndex
        )
        if !citations.contains(citation) {
          citations.append(citation)
        }
      }
    }

    for (index, chunk) in chunks.enumerated() where !supportedChunkIndices.contains(index) {
      guard let web = chunk.web, let uri = web.uri, !uri.isEmpty else { continue }
      let citation = ChatCitation(url: uri, title: web.title)
      if !citations.contains(citation) {
        citations.append(citation)
      }
    }

    return citations
  }

  private func normalizedToolCall(_ value: GeminiFunctionCall, index: Int) throws -> ChatToolCall {
    guard let name = value.name, !name.isEmpty else { throw ProviderError.invalidResponse }
    let rawID = value.id?.trimmingCharacters(in: .whitespacesAndNewlines)
    let id: String
    if let rawID, !rawID.isEmpty {
      id = rawID
    } else {
      id = "\(Self.syntheticCallIDPrefix)\(index)-\(UUID().uuidString.lowercased())"
    }
    return ChatToolCall(id: id, name: name, arguments: value.args ?? .object([:]))
  }

  private func promptBlockError(_ feedback: GeminiPromptFeedback?) -> (code: String, message: String)? {
    guard let reason = feedback?.blockReason?.trimmingCharacters(in: .whitespacesAndNewlines),
      !reason.isEmpty
    else { return nil }
    let detail = feedback?.blockReasonMessage?.trimmingCharacters(in: .whitespacesAndNewlines)
    let message: String
    if let detail, !detail.isEmpty {
      message = "Prompt blocked by Gemini (\(reason)): \(detail)"
    } else {
      message = "Prompt blocked by Gemini (\(reason))."
    }
    return (reason, message)
  }

  private func candidateStopError(
    finishReason: String?,
    finishMessage: String?
  ) -> (code: String, message: String)? {
    guard let reason = finishReason?.trimmingCharacters(in: .whitespacesAndNewlines),
      !reason.isEmpty
    else { return nil }
    let normalized = reason.uppercased()
    guard normalized != "STOP", normalized != "FINISH_REASON_UNSPECIFIED" else { return nil }

    let detail = finishMessage?.trimmingCharacters(in: .whitespacesAndNewlines)
    let base: String
    switch normalized {
    case "MAX_TOKENS":
      base = "Gemini reached the maximum output token limit before producing a response"
    case "SAFETY":
      base = "Response blocked by Gemini safety filters (SAFETY)"
    case "RECITATION":
      base = "Response blocked by Gemini recitation filters (RECITATION)"
    case "PROHIBITED_CONTENT", "BLOCKLIST", "SPII", "IMAGE_SAFETY", "IMAGE_PROHIBITED_CONTENT",
      "IMAGE_RECITATION":
      base = "Response blocked by Gemini (\(normalized))"
    case "MALFORMED_FUNCTION_CALL":
      base = "Gemini produced a malformed tool call (MALFORMED_FUNCTION_CALL)"
    case "UNEXPECTED_TOOL_CALL":
      base = "Gemini attempted an unexpected tool call (UNEXPECTED_TOOL_CALL)"
    case "TOO_MANY_TOOL_CALLS":
      base = "Gemini exceeded its tool call limit (TOO_MANY_TOOL_CALLS)"
    default:
      base = "Gemini stopped without producing a response (\(normalized))"
    }

    if let detail, !detail.isEmpty {
      return (normalized, "\(base): \(detail)")
    }
    return (normalized, "\(base).")
  }

  private func geminiContinuation(
    signatures: [String: String],
    hasToolCalls: Bool
  ) -> ProviderToolContinuation? {
    guard hasToolCalls, !signatures.isEmpty else { return nil }
    return ProviderToolContinuation(
      apiFamily: .geminiGenerateContent,
      payload: .object(signatures.mapValues(JSONValue.string))
    )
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

  private func isGeminiChatModelID(_ modelID: String) -> Bool {
    let id = modelID.lowercased()
    if id == "aqa" || id.hasPrefix("aqa-") {
      return false
    }
    let excludedFragments = [
      "-tts",
      "-image",
      "imagen",
      "veo",
      "lyria",
      "nano-banana",
      "native-audio",
      "-live",
      "transcribe",
      "decision",
      "robotics",
      "computer-use",
      "deep-research",
      "embedding",
    ]
    return !excludedFragments.contains(where: { id.contains($0) })
  }

  private func supportsSamplingParameters(_ modelID: String) -> Bool {
    let id = modelID.lowercased()
    return !id.hasPrefix("gemini-4")
      && !id.hasPrefix("gemini-helium")
      && !id.hasPrefix("gemini-3.8")
      && !id.hasPrefix("gemini-3.7")
      && !id.hasPrefix("gemini-3.6")
      && !id.hasPrefix("gemini-3.5-flash-lite")
  }

  private func requiresThoughtSignature(_ modelID: String) -> Bool {
    let id = modelID.lowercased()
    return id.hasPrefix("gemini-3") || id.hasPrefix("gemini-4") || id.hasPrefix("gemini-helium")
  }
}

private struct GeminiModelsResponse: Decodable {
  var models: [GeminiModelWire]
  var nextPageToken: String?

  init(from decoder: Decoder) throws {
    let container = try decoder.container(keyedBy: CodingKeys.self)
    models = try container.decodeIfPresent([GeminiModelWire].self, forKey: .models) ?? []
    nextPageToken = try container.decodeIfPresent(String.self, forKey: .nextPageToken)
  }

  enum CodingKeys: String, CodingKey {
    case models, nextPageToken
  }
}

private struct GeminiModelWire: Decodable {
  var name: String
  var baseModelID: String?
  var displayName: String?
  var inputTokenLimit: Int?
  var outputTokenLimit: Int?
  var supportedGenerationMethods: [String]?
  var thinking: Bool?

  enum CodingKeys: String, CodingKey {
    case name, displayName, inputTokenLimit, outputTokenLimit, supportedGenerationMethods, thinking
    case baseModelID = "baseModelId"
  }
}

private struct GeminiGenerateResponse: Decodable {
  var candidates: [GeminiCandidate]
  var promptFeedback: GeminiPromptFeedback?
  var usageMetadata: GeminiUsage?
  var modelVersion: String?
  var responseID: String?
  var error: GeminiAPIError?

  init(from decoder: Decoder) throws {
    let container = try decoder.container(keyedBy: CodingKeys.self)
    candidates = try container.decodeIfPresent([GeminiCandidate].self, forKey: .candidates) ?? []
    promptFeedback = try container.decodeIfPresent(GeminiPromptFeedback.self, forKey: .promptFeedback)
    usageMetadata = try container.decodeIfPresent(GeminiUsage.self, forKey: .usageMetadata)
    modelVersion = try container.decodeIfPresent(String.self, forKey: .modelVersion)
    responseID = try container.decodeIfPresent(String.self, forKey: .responseID)
    error = try container.decodeIfPresent(GeminiAPIError.self, forKey: .error)
  }

  enum CodingKeys: String, CodingKey {
    case candidates, promptFeedback, usageMetadata, modelVersion, error
    case responseID = "responseId"
  }
}

private struct GeminiPromptFeedback: Decodable {
  var blockReason: String?
  var blockReasonMessage: String?
}

private struct GeminiCandidate: Decodable {
  var content: GeminiContent?
  var finishReason: String?
  var finishMessage: String?
  var groundingMetadata: GeminiGroundingMetadata?
}

private struct GeminiGroundingMetadata: Decodable {
  var webSearchQueries: [String]?
  var groundingChunks: [GeminiGroundingChunk]?
  var groundingSupports: [GeminiGroundingSupport]?
}

private struct GeminiGroundingChunk: Decodable {
  var web: GeminiGroundingWeb?
}

private struct GeminiGroundingWeb: Decodable {
  var uri: String?
  var title: String?
}

private struct GeminiGroundingSupport: Decodable {
  var segment: GeminiGroundingSegment?
  var groundingChunkIndices: [Int]?
}

private struct GeminiGroundingSegment: Decodable {
  var startIndex: Int?
  var endIndex: Int?
  var text: String?
}

private struct GeminiContent: Decodable {
  var parts: [GeminiPart]
  init(from decoder: Decoder) throws {
    let container = try decoder.container(keyedBy: CodingKeys.self)
    parts = try container.decodeIfPresent([GeminiPart].self, forKey: .parts) ?? []
  }
  enum CodingKeys: String, CodingKey { case parts }
}

private struct GeminiPart: Decodable {
  var text: String?
  var thought: Bool?
  var functionCall: GeminiFunctionCall?
  var thoughtSignature: String?
}

private struct GeminiFunctionCall: Decodable {
  var id: String?
  var name: String?
  var args: JSONValue?
}

private struct GeminiUsage: Decodable {
  var promptTokenCount: Int?
  var candidatesTokenCount: Int?
  var cachedContentTokenCount: Int?
  var thoughtsTokenCount: Int?

  var normalized: ProviderUsage {
    let outputTokens: Int?
    if let candidatesTokenCount {
      outputTokens = candidatesTokenCount + (thoughtsTokenCount ?? 0)
    } else if let thoughtsTokenCount {
      outputTokens = thoughtsTokenCount
    } else {
      outputTokens = nil
    }
    return ProviderUsage(
      inputTokens: promptTokenCount,
      outputTokens: outputTokens,
      cachedInputTokens: cachedContentTokenCount ?? (promptTokenCount == nil ? nil : 0),
      reasoningTokens: thoughtsTokenCount
    )
  }
}

private struct GeminiAPIErrorDetail: Decodable {
  var reason: String?

  init(from decoder: Decoder) throws {
    let container = try decoder.container(keyedBy: CodingKeys.self)
    reason = try? container.decodeIfPresent(String.self, forKey: .reason)
  }

  enum CodingKeys: String, CodingKey { case reason }
}

private struct GeminiAPIError: Decodable {
  var code: Int?
  var message: String?
  var status: String?
  var details: [GeminiAPIErrorDetail]?

  var displayMessage: String {
    let trimmed = message?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
    if !trimmed.isEmpty { return trimmed }
    if let status = status?.trimmingCharacters(in: .whitespacesAndNewlines), !status.isEmpty {
      return "Gemini API error (\(status))."
    }
    return "Gemini API request failed."
  }

  var isInvalidAPIKey: Bool {
    if let details, details.contains(where: { detail in
      guard let reason = detail.reason?.uppercased() else { return false }
      return reason == "API_KEY_INVALID" || reason == "API_KEY_EXPIRED"
    }) {
      return true
    }
    let lowered = message?.lowercased() ?? ""
    return lowered.contains("api key not valid")
      || lowered.contains("api key expired")
      || lowered.contains("invalid api key")
  }
}

private struct GeminiErrorEnvelope: Decodable {
  var error: GeminiAPIError?
}
