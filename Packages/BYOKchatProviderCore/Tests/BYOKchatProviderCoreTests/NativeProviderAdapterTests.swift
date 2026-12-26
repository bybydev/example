import Foundation
import Testing

@testable import BYOKchatProviderCore

#if canImport(FoundationNetworking)
  import FoundationNetworking
#endif

private actor NativeMockTransport: ProviderHTTPTransport {
  var dataResponse: ProviderHTTPResponse
  var streamResponse: ProviderHTTPByteStream
  var requests: [URLRequest] = []

  init(
    data: Data = Data(),
    streamChunks: [Data] = [],
    statusCode: Int = 200,
    headers: [String: String] = [:]
  ) {
    dataResponse = ProviderHTTPResponse(statusCode: statusCode, headers: headers, data: data)
    streamResponse = ProviderHTTPByteStream(
      statusCode: statusCode,
      headers: headers,
      chunks: AsyncThrowingStream { continuation in
        for chunk in streamChunks { continuation.yield(chunk) }
        continuation.finish()
      }
    )
  }

  func data(for request: URLRequest) async throws -> ProviderHTTPResponse {
    requests.append(request)
    return dataResponse
  }

  func stream(for request: URLRequest) async throws -> ProviderHTTPByteStream {
    requests.append(request)
    return streamResponse
  }

  func lastRequest() -> URLRequest? { requests.last }
}

@Test func anthropicDiscoveryKeepsMissingAndNegativeCapabilitiesDistinct() async throws {
  let data = Data("""
    {"data":[{"id":"claude-sonnet-5-5","display_name":"Sonnet","capabilities":{"image_input":{"supported":false},"thinking":{"supported":false}}},{"id":"claude-unknown","display_name":"Unknown"}]}
    """.utf8)
  let adapter = AnthropicMessagesAdapter(definition: BuiltInProviders.anthropic,
    transport: NativeMockTransport(data: data))
  let models = try await adapter.listModels(account: nativeAccount("anthropic"))
  let sonnet = try #require(models.first { $0.id == "claude-sonnet-5-5" })
  let unknown = try #require(models.first { $0.id == "claude-unknown" })
  let resolved = ModelCapabilityResolver.resolve(kind: .anthropic, modelID: sonnet.id, model: sonnet)
  #expect(resolved[.imageInput] == .unsupported)
  #expect(resolved.reasoning.kind == .unsupported)
  #expect(resolved[.fileInput] == .supported)
  #expect(unknown.capabilityEvidence?.facts[.imageInput] == nil)
  #expect(unknown.capabilityEvidence?.facts[.reasoning] == nil)
}

@Test func anthropicLegacyThinkingBudgetUsesEnabledWireContract() async throws {
  let data = Data("""
    {"id":"msg","model":"claude-3-7-sonnet","content":[{"type":"text","text":"OK"}],"stop_reason":"end_turn"}
    """.utf8)
  let transport = NativeMockTransport(data: data)
  let adapter = AnthropicMessagesAdapter(definition: BuiltInProviders.anthropic, transport: transport)
  _ = try await adapter.generate(request: .init(model: "claude-3-7-sonnet",
    messages: [.init(role: .user, content: "Hello")],
    options: .init(maxOutputTokens: 4_096, reasoning: .init(enabled: true, maxTokens: 1_024))),
    account: nativeAccount("anthropic"))
  let request = try #require(await transport.lastRequest())
  let bytes = try #require(request.httpBody)
  let body = try #require(JSONDecoder.provider.decode(JSONValue.self, from: bytes).objectValue)
  #expect(body["thinking"] == .object(["type": .string("enabled"), "budget_tokens": .number(1_024)]))
  #expect(body["output_config"] == nil)
}

@Test func geminiAutomaticBudgetAndOffSerializeAsDifferentValues() async throws {
  for tokens in [-1, 0] {
    let data = Data("""
      {"candidates":[{"content":{"role":"model","parts":[{"text":"OK"}]},"finishReason":"STOP"}]}
      """.utf8)
    let transport = NativeMockTransport(data: data)
    let adapter = GeminiGenerateContentAdapter(definition: BuiltInProviders.gemini, transport: transport)
    let reasoning = tokens == 0 ? ReasoningOptions(enabled: false) : ReasoningOptions(enabled: true, maxTokens: tokens)
    _ = try await adapter.generate(request: .init(model: "gemini-2.5-flash",
      messages: [.init(role: .user, content: "Hello")], options: .init(reasoning: reasoning)),
      account: nativeAccount("gemini"))
    let request = try #require(await transport.lastRequest())
    let bytes = try #require(request.httpBody)
    let root = try #require(JSONDecoder.provider.decode(JSONValue.self, from: bytes).objectValue)
    let generation = try #require(root["generationConfig"]?.objectValue)
    let thinking = try #require(generation["thinkingConfig"]?.objectValue)
    #expect(thinking["thinkingBudget"] == .number(Double(tokens)))
    #expect(thinking["thinkingLevel"] == nil)
  }
}

private func nativeAccount(_ providerID: ProviderID) -> ResolvedProviderAccount {
  ResolvedProviderAccount(
    kind: ProviderKind(providerID: providerID),
    id: ProviderAccountID(rawValue: "native-account"),
    providerID: providerID,
    label: "Native",
    apiKey: "secret"
  )
}

@Test func anthropicUsesMessagesAPIHeadersAndSeparatesThinking() async throws {
  let response = Data(
    """
    {"id":"msg_1","model":"claude-sonnet-5","content":[{"type":"thinking","thinking":"Plan briefly."},{"type":"text","text":"OK"}],"stop_reason":"end_turn","usage":{"input_tokens":10,"output_tokens":4,"cache_read_input_tokens":2,"output_tokens_details":{"thinking_tokens":2}}}
    """.utf8
  )
  let transport = NativeMockTransport(data: response)
  let adapter = AnthropicMessagesAdapter(definition: BuiltInProviders.anthropic, transport: transport)
  let image = ChatAttachment(
    kind: .image,
    filename: "photo.jpg",
    mimeType: "image/jpeg",
    data: Data([0x01, 0x02])
  )

  let result = try await adapter.generate(
    request: ProviderRequest(
      model: "claude-sonnet-5",
      messages: [
        .init(role: .system, content: "Be concise."),
        .init(role: .user, content: "Describe this.", attachments: [image]),
      ],
      options: .init(
        temperature: 0.7,
        maxOutputTokens: 512,
        reasoning: .init(enabled: true, effort: .medium)
      )
    ),
    account: nativeAccount("anthropic")
  )

  #expect(result.text == "OK")
  #expect(result.reasoning == "Plan briefly.")
  #expect(result.usage?.inputTokens == 12)
  #expect(result.usage?.reasoningTokens == 2)

  let recordedRequest = await transport.lastRequest()
  let request = try #require(recordedRequest)
  #expect(request.url?.path == "/v1/messages")
  #expect(request.value(forHTTPHeaderField: "x-api-key") == "secret")
  #expect(request.value(forHTTPHeaderField: "anthropic-version") == "2023-06-01")

  let body = try #require(request.httpBody)
  let object = try JSONDecoder.provider.decode(JSONValue.self, from: body)
  guard case .object(let root) = object else {
    Issue.record("Expected Anthropic object body")
    return
  }
  #expect(
    root["system"] == .array([
      .object([
        "type": .string("text"),
        "text": .string("Be concise."),
        "cache_control": .object(["type": .string("ephemeral")]),
      ])
    ])
  )
  #expect(root["temperature"] == nil)
  guard case .object(let thinking)? = root["thinking"] else {
    Issue.record("Missing Anthropic thinking config")
    return
  }
  #expect(thinking["type"] == .string("adaptive"))
  guard case .object(let outputConfig)? = root["output_config"] else {
    Issue.record("Missing Anthropic effort config")
    return
  }
  #expect(outputConfig["effort"] == .string("medium"))
}

@Test func anthropicStreamHandlesThinkingTextUsageAndStop() async throws {
  let stream = """
    event: message_start
    data: {"type":"message_start","message":{"id":"msg_2","model":"claude-opus-5","usage":{"input_tokens":7,"output_tokens":0}}}

    event: content_block_delta
    data: {"type":"content_block_delta","index":0,"delta":{"type":"thinking_delta","thinking":"Think "}}

    event: content_block_delta
    data: {"type":"content_block_delta","index":1,"delta":{"type":"text_delta","text":"Answer"}}

    event: message_delta
    data: {"type":"message_delta","delta":{"stop_reason":"end_turn"},"usage":{"output_tokens":5,"output_tokens_details":{"thinking_tokens":2}}}

    event: message_stop
    data: {"type":"message_stop"}

    """
  let transport = NativeMockTransport(streamChunks: [Data(stream.utf8)])
  let adapter = AnthropicMessagesAdapter(definition: BuiltInProviders.anthropic, transport: transport)

  var events: [ProviderStreamEvent] = []
  for try await event in adapter.stream(
    request: ProviderRequest(
      model: "claude-opus-5",
      messages: [.init(role: .user, content: "Hello")]
    ),
    account: nativeAccount("anthropic")
  ) {
    events.append(event)
  }

  #expect(events.contains(.reasoningDelta("Think ")))
  #expect(events.contains(.textDelta("Answer")))
  guard case .completed(let final) = events.last else {
    Issue.record("Missing Anthropic completion")
    return
  }
  #expect(final.text == "Answer")
  #expect(final.reasoning == "Think ")
  #expect(final.finishReason == "end_turn")
  #expect(final.usage?.inputTokens == 7)
  #expect(final.usage?.outputTokens == 5)
}

@Test func anthropicModelDiscoveryUsesCapabilities() async throws {
  let response = Data(
    """
    {"data":[{"id":"claude-test","display_name":"Claude Test","max_input_tokens":200000,"max_tokens":32000,"capabilities":{"image_input":{"supported":true},"pdf_input":{"supported":true},"thinking":{"supported":true}}}]}
    """.utf8
  )
  let transport = NativeMockTransport(data: response)
  let adapter = AnthropicMessagesAdapter(definition: BuiltInProviders.anthropic, transport: transport)
  let models = try await adapter.listModels(account: nativeAccount("anthropic"))
  let model = try #require(models.first { $0.id == "claude-test" })
  #expect(model.contextWindow == 200_000)
  #expect(model.maxOutputTokens == 32_000)
  #expect(model.inputModalities.contains("image"))
  #expect(model.inputModalities.contains("file"))
  #expect(model.supportedParameters.contains("thinking"))
}

@Test func geminiUsesGenerateContentWithInlineDataAndThoughtSummary() async throws {
  let response = Data(
    """
    {"responseId":"resp_1","modelVersion":"gemini-3.6-flash","candidates":[{"content":{"role":"model","parts":[{"text":"Reasoning summary","thought":true},{"text":"Done"}]},"finishReason":"STOP"}],"usageMetadata":{"promptTokenCount":8,"candidatesTokenCount":5,"cachedContentTokenCount":1,"thoughtsTokenCount":2}}
    """.utf8
  )
  let transport = NativeMockTransport(data: response)
  let adapter = GeminiGenerateContentAdapter(definition: BuiltInProviders.gemini, transport: transport)
  let image = ChatAttachment(
    kind: .image,
    filename: "photo.jpg",
    mimeType: "image/jpeg",
    data: Data([0x01, 0x02])
  )

  let result = try await adapter.generate(
    request: ProviderRequest(
      model: "gemini-3.6-flash",
      messages: [
        .init(role: .system, content: "Be concise."),
        .init(role: .user, content: "Describe this.", attachments: [image]),
      ],
      options: .init(
        temperature: 0.7,
        topP: 0.9,
        maxOutputTokens: 512,
        reasoning: .init(enabled: true, effort: .low)
      )
    ),
    account: nativeAccount("gemini")
  )

  #expect(result.text == "Done")
  #expect(result.reasoning == "Reasoning summary")
  #expect(result.usage?.reasoningTokens == 2)

  let recordedRequest = await transport.lastRequest()
  let request = try #require(recordedRequest)
  #expect(request.url?.path.contains("/models/gemini-3.6-flash:generateContent") == true)
  #expect(request.value(forHTTPHeaderField: "x-goog-api-key") == "secret")
  let body = try #require(request.httpBody)
  let object = try JSONDecoder.provider.decode(JSONValue.self, from: body)
  guard case .object(let root) = object,
    case .object(let generation)? = root["generationConfig"],
    case .object(let thinking)? = generation["thinkingConfig"]
  else {
    Issue.record("Missing Gemini generation config")
    return
  }
  #expect(generation["temperature"] == nil)
  #expect(generation["topP"] == nil)
  #expect(thinking["includeThoughts"] == .bool(true))
  #expect(thinking["thinkingLevel"] == .string("low"))
  guard case .array(let contents)? = root["contents"],
    case .object(let user) = contents[0],
    case .array(let parts)? = user["parts"]
  else {
    Issue.record("Missing Gemini content parts")
    return
  }
  #expect(parts.count == 2)
}

@Test func geminiStreamUsesSSEAndEmitsThoughtsSeparately() async throws {
  let stream = """
    data: {"responseId":"resp_2","modelVersion":"gemini-3.6-flash","candidates":[{"content":{"parts":[{"text":"Think ","thought":true}]}}]}

    data: {"responseId":"resp_2","candidates":[{"content":{"parts":[{"text":"Answer"}]},"finishReason":"STOP"}],"usageMetadata":{"promptTokenCount":6,"candidatesTokenCount":4,"thoughtsTokenCount":2}}

    """
  let transport = NativeMockTransport(streamChunks: [Data(stream.utf8)])
  let adapter = GeminiGenerateContentAdapter(definition: BuiltInProviders.gemini, transport: transport)

  var events: [ProviderStreamEvent] = []
  for try await event in adapter.stream(
    request: ProviderRequest(
      model: "gemini-3.6-flash",
      messages: [.init(role: .user, content: "Hello")],
      options: .init(reasoning: .init(enabled: true))
    ),
    account: nativeAccount("gemini")
  ) {
    events.append(event)
  }

  #expect(events.contains(.reasoningDelta("Think ")))
  #expect(events.contains(.textDelta("Answer")))
  guard case .completed(let final) = events.last else {
    Issue.record("Missing Gemini completion")
    return
  }
  #expect(final.finishReason == "STOP")
  #expect(final.usage?.inputTokens == 6)
  let recordedRequest = await transport.lastRequest()
  let request = try #require(recordedRequest)
  let components = try #require(URLComponents(url: request.url!, resolvingAgainstBaseURL: false))
  #expect(components.queryItems?.contains { $0.name == "alt" && $0.value == "sse" } == true)
}

@Test func geminiModelDiscoveryFiltersToGenerateContentModels() async throws {
  let response = Data(
    """
    {"models":[{"name":"models/gemini-3.6-flash","baseModelId":"gemini-3.6-flash","displayName":"Gemini 3.6 Flash","inputTokenLimit":1048576,"outputTokenLimit":65536,"supportedGenerationMethods":["generateContent"],"thinking":true},{"name":"models/embed-test","baseModelId":"embed-test","displayName":"Embed","supportedGenerationMethods":["embedContent"]}]}
    """.utf8
  )
  let transport = NativeMockTransport(data: response)
  let adapter = GeminiGenerateContentAdapter(definition: BuiltInProviders.gemini, transport: transport)
  let models = try await adapter.listModels(account: nativeAccount("gemini"))
  let model = try #require(models.first { $0.id == "gemini-3.6-flash" })
  #expect(model.contextWindow == 1_048_576)
  #expect(model.maxOutputTokens == 65_536)
  #expect(model.supportedParameters.contains("thinkingConfig"))
  #expect(model.supportedParameters.contains("temperature") == false)
  #expect(model.supportedParameters.contains("topP") == false)
  #expect(models.contains { $0.id == "embed-test" } == false)
}


@Test func anthropicCacheWriteDimensionsAndMissingInputSurviveNormalization() async throws {
  let data = Data(#"{"model":"claude-sonnet-5","content":[{"type":"text","text":"OK"}],"usage":{"input_tokens":100,"output_tokens":10,"cache_read_input_tokens":20,"cache_creation_input_tokens":30,"cache_creation":{"ephemeral_1h_input_tokens":10}}}"#.utf8)
  let adapter = AnthropicMessagesAdapter(definition: BuiltInProviders.anthropic, transport: NativeMockTransport(data: data))
  let response = try await adapter.generate(request: .init(model: "claude-sonnet-5", messages: [.init(role: .user, content: "Hi")]), account: nativeAccount("anthropic"))
  #expect(response.usage?.inputTokens == 150)
  #expect(response.usage?.cachedInputTokens == 20)
  #expect(response.usage?.cacheWriteTokens == 30)
  #expect(response.usage?.longCacheWriteTokens == 10)
  let missing = Data(#"{"model":"claude-sonnet-5","content":[{"type":"text","text":"OK"}],"usage":{"output_tokens":10}}"#.utf8)
  let missingAdapter = AnthropicMessagesAdapter(definition: BuiltInProviders.anthropic, transport: NativeMockTransport(data: missing))
  let partial = try await missingAdapter.generate(request: .init(model: "claude-sonnet-5", messages: [.init(role: .user, content: "Hi")]), account: nativeAccount("anthropic"))
  #expect(partial.usage?.inputTokens == nil)
}

@Test func anthropicRequestBodyPlacesEphemeralCacheBreakpointsOnSystemLastToolAndLastMessage() throws {
  let adapter = AnthropicMessagesAdapter(definition: BuiltInProviders.anthropic)
  let toolA = ChatToolDefinition(
    name: "first_tool",
    description: "First",
    inputSchema: .object(["type": .string("object")])
  )
  let toolB = ChatToolDefinition(
    name: "second_tool",
    description: "Second",
    inputSchema: .object(["type": .string("object")])
  )
  let request = ProviderRequest(
    model: "claude-sonnet-5",
    messages: [
      .init(role: .system, content: "You are a helpful coding assistant."),
      .init(role: .user, content: "First question"),
      .init(role: .assistant, content: "First answer"),
      .init(role: .user, content: "Follow-up question"),
    ],
    tools: [toolA, toolB]
  )

  let body = try adapter.requestBody(request, streaming: false)
  let expectedCacheControl: JSONValue = .object(["type": .string("ephemeral")])

  // Breakpoint 1: system block
  guard case .array(let systemBlocks)? = body["system"],
    systemBlocks.count == 1,
    case .object(let systemBlock) = systemBlocks[0]
  else {
    Issue.record("Expected Anthropic system block array with cache_control")
    return
  }
  #expect(systemBlock["text"] == .string("You are a helpful coding assistant."))
  #expect(systemBlock["cache_control"] == expectedCacheControl)

  // Breakpoint 2: last tool only
  guard case .array(let tools)? = body["tools"], tools.count == 2,
    case .object(let firstTool) = tools[0],
    case .object(let secondTool) = tools[1]
  else {
    Issue.record("Expected two Anthropic tools")
    return
  }
  #expect(firstTool["cache_control"] == nil)
  #expect(secondTool["cache_control"] == expectedCacheControl)

  // Breakpoint 3: last cacheable message only
  guard case .array(let messages)? = body["messages"], messages.count == 3,
    case .object(let firstUser) = messages[0],
    case .object(let lastUser) = messages[2],
    case .array(let lastBlocks)? = lastUser["content"],
    case .object(let lastBlock) = lastBlocks.last
  else {
    Issue.record("Expected cache breakpoint on last Anthropic message")
    return
  }
  #expect(firstUser["content"] == .string("First question"))
  #expect(lastBlock["text"] == .string("Follow-up question"))
  #expect(lastBlock["cache_control"] == expectedCacheControl)
}

@Test func geminiBillsThinkingAsOutputAndAllowsImplicitCacheHitsWithoutUnpricedFlag() async throws {
  let data = Data(#"{"modelVersion":"gemini-3.6-flash","candidates":[{"content":{"parts":[{"text":"OK"}]},"finishReason":"STOP"}],"usageMetadata":{"promptTokenCount":100,"candidatesTokenCount":10,"thoughtsTokenCount":20,"cachedContentTokenCount":5}}"#.utf8)
  let adapter = GeminiGenerateContentAdapter(definition: BuiltInProviders.gemini, transport: NativeMockTransport(data: data))
  let response = try await adapter.generate(request: .init(model: "gemini-3.6-flash", messages: [.init(role: .user, content: "Hi")]), account: nativeAccount("gemini"))
  #expect(response.usage?.outputTokens == 30)
  #expect(response.usage?.reasoningTokens == 20)
  #expect(response.usage?.cachedInputTokens == 5)
  #expect(response.usage?.hasUnpricedCharges == nil)
}

@Test func gemini4HydrogenSendsThinkingLevelXHighAndStripsSamplingParameters() async throws {
  let response = Data(
    """
    {"responseId":"resp_g4","modelVersion":"gemini-4-hydrogen","candidates":[{"content":{"role":"model","parts":[{"text":"Plan","thought":true},{"text":"Done"}]},"finishReason":"STOP"}],"usageMetadata":{"promptTokenCount":12,"thoughtsTokenCount":18}}
    """.utf8
  )
  let transport = NativeMockTransport(data: response)
  let adapter = GeminiGenerateContentAdapter(definition: BuiltInProviders.gemini, transport: transport)

  let result = try await adapter.generate(
    request: ProviderRequest(
      model: "gemini-4-hydrogen",
      messages: [.init(role: .user, content: "Solve this.")],
      options: .init(
        temperature: 0.5,
        topP: 0.8,
        maxOutputTokens: 1_024,
        reasoning: .init(enabled: true, effort: .xhigh)
      )
    ),
    account: nativeAccount("gemini")
  )
  #expect(result.text == "Done")
  #expect(result.reasoning == "Plan")
  #expect(result.usage?.outputTokens == 18)
  #expect(result.usage?.reasoningTokens == 18)

  let request = try #require(await transport.lastRequest())
  let bytes = try #require(request.httpBody)
  let root = try #require(JSONDecoder.provider.decode(JSONValue.self, from: bytes).objectValue)
  let generation = try #require(root["generationConfig"]?.objectValue)
  let thinking = try #require(generation["thinkingConfig"]?.objectValue)
  #expect(generation["temperature"] == nil)
  #expect(generation["topP"] == nil)
  #expect(thinking["includeThoughts"] == .bool(true))
  #expect(thinking["thinkingLevel"] == .string("xhigh"))
  #expect(thinking["thinkingBudget"] == nil)
}

private actor QueuedMockTransport: ProviderHTTPTransport {
  var responses: [ProviderHTTPResponse]
  var requests: [URLRequest] = []

  init(responses: [ProviderHTTPResponse]) {
    self.responses = responses
  }

  func data(for request: URLRequest) async throws -> ProviderHTTPResponse {
    requests.append(request)
    return responses.removeFirst()
  }

  func stream(for request: URLRequest) async throws -> ProviderHTTPByteStream {
    requests.append(request)
    return ProviderHTTPByteStream(
      statusCode: 200,
      headers: [:],
      chunks: AsyncThrowingStream { $0.finish() }
    )
  }

  func recordedRequests() -> [URLRequest] { requests }
}

@Test func geminiModelDiscoveryPaginatesAndPrefersCallableResourceName() async throws {
  let page1 = Data(
    """
    {"models":[{"name":"models/gemini-3.1-pro-preview","baseModelId":"gemini-3.1-pro","displayName":"Gemini 3.1 Pro Preview","inputTokenLimit":1048576,"outputTokenLimit":65536,"supportedGenerationMethods":["generateContent"],"thinking":true}],"nextPageToken":"page-2"}
    """.utf8
  )
  let page2 = Data(
    """
    {"models":[{"name":"models/gemini-4-neon","baseModelId":"","displayName":"Gemini 4 Neon","inputTokenLimit":1048576,"outputTokenLimit":65536,"supportedGenerationMethods":["generateContent"],"thinking":true}]}
    """.utf8
  )
  let transport = QueuedMockTransport(responses: [
    ProviderHTTPResponse(statusCode: 200, headers: [:], data: page1),
    ProviderHTTPResponse(statusCode: 200, headers: [:], data: page2),
  ])
  let adapter = GeminiGenerateContentAdapter(definition: BuiltInProviders.gemini, transport: transport)
  let models = try await adapter.listModels(account: nativeAccount("gemini"))

  let preview = try #require(models.first { $0.id == "gemini-3.1-pro-preview" })
  #expect(preview.supportedParameters.contains("thinkingConfig"))
  let neon = try #require(models.first { $0.id == "gemini-4-neon" })
  #expect(neon.supportedParameters.contains("temperature") == false)
  #expect(neon.supportedParameters.contains("topP") == false)

  let requests = await transport.recordedRequests()
  #expect(requests.count == 2)
  #expect(requests[0].url?.query?.contains("pageSize=1000") == true)
  #expect(requests[1].url?.query?.contains("pageToken=page-2") == true)
}

@Test func geminiSurfacesPromptFeedbackBlockReasonInGenerateAndStream() async throws {
  let blockedJSON = Data(
    """
    {"promptFeedback":{"blockReason":"SAFETY","blockReasonMessage":"Blocked for safety."}}
    """.utf8
  )
  let generateAdapter = GeminiGenerateContentAdapter(
    definition: BuiltInProviders.gemini,
    transport: NativeMockTransport(data: blockedJSON)
  )
  do {
    _ = try await generateAdapter.generate(
      request: .init(model: "gemini-4-carbon", messages: [.init(role: .user, content: "Test")]),
      account: nativeAccount("gemini")
    )
    Issue.record("Expected promptFeedback block error in generate")
  } catch ProviderError.provider(_, let message) {
    #expect(message.contains("SAFETY"))
    #expect(message.contains("Blocked for safety."))
  }

  let sse = "data: {\"promptFeedback\":{\"blockReason\":\"PROHIBITED_CONTENT\"}}\n\n"
  let streamAdapter = GeminiGenerateContentAdapter(
    definition: BuiltInProviders.gemini,
    transport: NativeMockTransport(streamChunks: [Data(sse.utf8)])
  )
  do {
    for try await _ in streamAdapter.stream(
      request: .init(model: "gemini-4-carbon", messages: [.init(role: .user, content: "Test")]),
      account: nativeAccount("gemini")
    ) {}
    Issue.record("Expected promptFeedback block error in stream")
  } catch ProviderError.midStreamProvider(let code, let message) {
    #expect(code == "PROHIBITED_CONTENT")
    #expect(message.contains("PROHIBITED_CONTENT"))
  }
}

@Test func anthropicModelDiscoveryPaginatesWithLimitAndAfterID() async throws {
  let page1 = Data(
    """
    {"data":[{"id":"claude-sonnet-5-5","display_name":"Claude Sonnet 5.5","max_input_tokens":1000000,"max_tokens":128000}],"has_more":true,"last_id":"claude-sonnet-5-5"}
    """.utf8
  )
  let page2 = Data(
    """
    {"data":[{"id":"claude-haiku-5-5","display_name":"Claude Haiku 5.5","max_input_tokens":1000000,"max_tokens":128000}],"has_more":false,"last_id":"claude-haiku-5-5"}
    """.utf8
  )
  let transport = QueuedMockTransport(responses: [
    ProviderHTTPResponse(statusCode: 200, headers: [:], data: page1),
    ProviderHTTPResponse(statusCode: 200, headers: [:], data: page2),
  ])
  let adapter = AnthropicMessagesAdapter(definition: BuiltInProviders.anthropic, transport: transport)
  let models = try await adapter.listModels(account: nativeAccount("anthropic"))
  #expect(models.contains { $0.id == "claude-sonnet-5-5" })
  #expect(models.contains { $0.id == "claude-haiku-5-5" })

  let requests = await transport.recordedRequests()
  #expect(requests.count == 2)
  #expect(requests[0].url?.query?.contains("limit=1000") == true)
  #expect(requests[1].url?.query?.contains("after_id=claude-sonnet-5-5") == true)
}

@Test func anthropicUsesHigherDefaultMaxTokensWhenReasoningIsActive() async throws {
  let data = Data(#"{"id":"msg_1","model":"claude-haiku-5-5","content":[{"type":"text","text":"OK"}],"stop_reason":"end_turn"}"#.utf8)
  let transport = NativeMockTransport(data: data)
  let adapter = AnthropicMessagesAdapter(definition: BuiltInProviders.anthropic, transport: transport)

  _ = try await adapter.generate(
    request: .init(
      model: "claude-haiku-5-5",
      messages: [.init(role: .user, content: "Hi")],
      options: .init(reasoning: .init(enabled: true, effort: .high))
    ),
    account: nativeAccount("anthropic")
  )
  let withReasoning = try #require(await transport.lastRequest()?.httpBody)
  let withReasoningBody = try #require(JSONDecoder.provider.decode(JSONValue.self, from: withReasoning).objectValue)
  #expect(withReasoningBody["max_tokens"] == .number(16_384))
  #expect(withReasoningBody["output_config"] == .object(["effort": .string("high")]))

  _ = try await adapter.generate(
    request: .init(
      model: "claude-haiku-5-5",
      messages: [.init(role: .user, content: "Hi")],
      options: .init(reasoning: .init(enabled: false))
    ),
    account: nativeAccount("anthropic")
  )
  let withoutReasoning = try #require(await transport.lastRequest()?.httpBody)
  let withoutReasoningBody = try #require(JSONDecoder.provider.decode(JSONValue.self, from: withoutReasoning).objectValue)
  #expect(withoutReasoningBody["max_tokens"] == .number(4_096))
  #expect(withoutReasoningBody["thinking"] == .object(["type": .string("disabled")]))
  #expect(withoutReasoningBody["output_config"] == nil)
}

@Test func anthropicSurfacesRefusalStopReasonAndOverloaded529() async throws {
  let refusalData = Data(#"{"id":"msg_ref","model":"claude-sonnet-5-5","content":[],"stop_reason":"refusal"}"#.utf8)
  let refusalAdapter = AnthropicMessagesAdapter(
    definition: BuiltInProviders.anthropic,
    transport: NativeMockTransport(data: refusalData)
  )
  do {
    _ = try await refusalAdapter.generate(
      request: .init(model: "claude-sonnet-5-5", messages: [.init(role: .user, content: "Test")]),
      account: nativeAccount("anthropic")
    )
    Issue.record("Expected refusal error in generate")
  } catch ProviderError.provider(_, let message) {
    #expect(message.lowercased().contains("refused"))
  }

  let overloadedAdapter = AnthropicMessagesAdapter(
    definition: BuiltInProviders.anthropic,
    transport: NativeMockTransport(data: Data(), statusCode: 529)
  )
  do {
    _ = try await overloadedAdapter.generate(
      request: .init(model: "claude-sonnet-5-5", messages: [.init(role: .user, content: "Test")]),
      account: nativeAccount("anthropic")
    )
    Issue.record("Expected 529 overloaded error")
  } catch ProviderError.provider(let status, let message) {
    #expect(status == 529)
    #expect(message.lowercased().contains("overloaded"))
  }
}

@Test func anthropicBaseURLOverrideEndingInV1DoesNotDuplicateV1Path() async throws {
  let modelsPayload = Data(#"{"data":[{"id":"claude-sonnet-5-5","display_name":"Claude Sonnet 5.5"}]}"#.utf8)
  let generatePayload = Data(#"{"id":"msg_v1","model":"claude-sonnet-5-5","content":[{"type":"text","text":"OK"}],"stop_reason":"end_turn"}"#.utf8)
  let streamPayload = Data(
    """
    event: message_start
    data: {"type":"message_start","message":{"id":"msg_v1s","model":"claude-sonnet-5-5","usage":{"input_tokens":5,"output_tokens":0}}}

    event: content_block_delta
    data: {"type":"content_block_delta","index":0,"delta":{"type":"text_delta","text":"OK"}}

    event: message_delta
    data: {"type":"message_delta","delta":{"stop_reason":"end_turn"},"usage":{"output_tokens":2}}

    event: message_stop
    data: {"type":"message_stop"}

    """.utf8
  )

  var directV1Account = nativeAccount("anthropic")
  directV1Account.baseURLOverride = URL(string: "https://api.anthropic.com/v1")

  let modelsTransport = NativeMockTransport(data: modelsPayload)
  let modelsAdapter = AnthropicMessagesAdapter(definition: BuiltInProviders.anthropic, transport: modelsTransport)
  _ = try await modelsAdapter.listModels(account: directV1Account)
  let modelsRequest = try #require(await modelsTransport.lastRequest())
  #expect(modelsRequest.url?.path == "/v1/models")

  var proxyV1Account = nativeAccount("anthropic")
  proxyV1Account.baseURLOverride = URL(string: "https://proxy.example.com/anthropic/v1/")

  let generateTransport = NativeMockTransport(data: generatePayload)
  let generateAdapter = AnthropicMessagesAdapter(definition: BuiltInProviders.anthropic, transport: generateTransport)
  _ = try await generateAdapter.generate(
    request: .init(model: "claude-sonnet-5-5", messages: [.init(role: .user, content: "Hi")]),
    account: proxyV1Account
  )
  let generateRequest = try #require(await generateTransport.lastRequest())
  #expect(generateRequest.url?.path == "/anthropic/v1/messages")

  let streamTransport = NativeMockTransport(streamChunks: [streamPayload])
  let streamAdapter = AnthropicMessagesAdapter(definition: BuiltInProviders.anthropic, transport: streamTransport)
  for try await _ in streamAdapter.stream(
    request: .init(model: "claude-sonnet-5-5", messages: [.init(role: .user, content: "Hi")]),
    account: proxyV1Account
  ) {}
  let streamRequest = try #require(await streamTransport.lastRequest())
  #expect(streamRequest.url?.path == "/anthropic/v1/messages")
}

@Test func anthropicTestConnectionAdaptsProbeToModelReasoningPolicy() async throws {
  let okResponse = Data(#"{"id":"msg_ok","model":"claude-sonnet-5-5","content":[{"type":"text","text":"OK"}],"stop_reason":"end_turn"}"#.utf8)

  let alwaysOnTransport = NativeMockTransport(data: okResponse)
  let alwaysOnAdapter = AnthropicMessagesAdapter(definition: BuiltInProviders.anthropic, transport: alwaysOnTransport)
  try await alwaysOnAdapter.testConnection(account: nativeAccount("anthropic"), model: "claude-sonnet-5-5")
  let alwaysOnBytes = try #require(await alwaysOnTransport.lastRequest()?.httpBody)
  let alwaysOnBody = try #require(JSONDecoder.provider.decode(JSONValue.self, from: alwaysOnBytes).objectValue)
  #expect(alwaysOnBody["max_tokens"] == .number(512))
  #expect(alwaysOnBody["thinking"] == .object(["type": .string("adaptive"), "display": .string("omitted")]))
  #expect(alwaysOnBody["output_config"] == .object(["effort": .string("low")]))

  let allowsOffTransport = NativeMockTransport(data: okResponse)
  let allowsOffAdapter = AnthropicMessagesAdapter(definition: BuiltInProviders.anthropic, transport: allowsOffTransport)
  try await allowsOffAdapter.testConnection(account: nativeAccount("anthropic"), model: "claude-haiku-5-5")
  let allowsOffBytes = try #require(await allowsOffTransport.lastRequest()?.httpBody)
  let allowsOffBody = try #require(JSONDecoder.provider.decode(JSONValue.self, from: allowsOffBytes).objectValue)
  #expect(allowsOffBody["max_tokens"] == .number(64))
  #expect(allowsOffBody["thinking"] == .object(["type": .string("disabled")]))
  #expect(allowsOffBody["output_config"] == nil)

  let nonReasoningTransport = NativeMockTransport(data: okResponse)
  let nonReasoningAdapter = AnthropicMessagesAdapter(definition: BuiltInProviders.anthropic, transport: nonReasoningTransport)
  try await nonReasoningAdapter.testConnection(account: nativeAccount("anthropic"), model: "claude-3-haiku-20240307")
  let nonReasoningBytes = try #require(await nonReasoningTransport.lastRequest()?.httpBody)
  let nonReasoningBody = try #require(JSONDecoder.provider.decode(JSONValue.self, from: nonReasoningBytes).objectValue)
  #expect(nonReasoningBody["max_tokens"] == .number(64))
  #expect(nonReasoningBody["thinking"] == nil)
  #expect(nonReasoningBody["output_config"] == nil)

  let unknownTransport = NativeMockTransport(data: okResponse)
  let unknownAdapter = AnthropicMessagesAdapter(definition: BuiltInProviders.anthropic, transport: unknownTransport)
  try await unknownAdapter.testConnection(account: nativeAccount("anthropic"), model: "claude-future-unknown")
  let unknownBytes = try #require(await unknownTransport.lastRequest()?.httpBody)
  let unknownBody = try #require(JSONDecoder.provider.decode(JSONValue.self, from: unknownBytes).objectValue)
  #expect(unknownBody["max_tokens"] == .number(512))
  #expect(unknownBody["thinking"] == nil)
  #expect(unknownBody["output_config"] == nil)
}

@Test func anthropicDefaultMaxTokensUsesReasoningCeilingForAlwaysOnThinkingModels() async throws {
  let okResponse = Data(#"{"id":"msg_1","model":"claude-sonnet-5-5","content":[{"type":"text","text":"OK"}],"stop_reason":"end_turn"}"#.utf8)
  let transport = NativeMockTransport(data: okResponse)
  let adapter = AnthropicMessagesAdapter(definition: BuiltInProviders.anthropic, transport: transport)

  _ = try await adapter.generate(
    request: .init(model: "claude-sonnet-5-5", messages: [.init(role: .user, content: "Hi")]),
    account: nativeAccount("anthropic")
  )
  let sonnetBytes = try #require(await transport.lastRequest()?.httpBody)
  let sonnetBody = try #require(JSONDecoder.provider.decode(JSONValue.self, from: sonnetBytes).objectValue)
  #expect(sonnetBody["max_tokens"] == .number(16_384))

  _ = try await adapter.generate(
    request: .init(model: "claude-haiku-5-5", messages: [.init(role: .user, content: "Hi")]),
    account: nativeAccount("anthropic")
  )
  let haikuBytes = try #require(await transport.lastRequest()?.httpBody)
  let haikuBody = try #require(JSONDecoder.provider.decode(JSONValue.self, from: haikuBytes).objectValue)
  #expect(haikuBody["max_tokens"] == .number(4_096))

  _ = try await adapter.generate(
    request: .init(model: "claude-3-haiku-20240307", messages: [.init(role: .user, content: "Hi")]),
    account: nativeAccount("anthropic")
  )
  let legacyBytes = try #require(await transport.lastRequest()?.httpBody)
  let legacyBody = try #require(JSONDecoder.provider.decode(JSONValue.self, from: legacyBytes).objectValue)
  #expect(legacyBody["max_tokens"] == .number(4_096))
}

@Test func anthropicSurfacesRefusalEvenWhenThinkingPrecededRefusal() async throws {
  let generateRefusal = Data(
    #"{"id":"msg_ref2","model":"claude-sonnet-5-5","content":[{"type":"thinking","thinking":"Checking safety policy."}],"stop_reason":"refusal","stop_details":{"type":"refusal","category":"cyber","explanation":"Cannot assist with that request."}}"#.utf8
  )
  let generateAdapter = AnthropicMessagesAdapter(
    definition: BuiltInProviders.anthropic,
    transport: NativeMockTransport(data: generateRefusal)
  )
  do {
    _ = try await generateAdapter.generate(
      request: .init(model: "claude-sonnet-5-5", messages: [.init(role: .user, content: "Test")]),
      account: nativeAccount("anthropic")
    )
    Issue.record("Expected refusal error in generate even with thinking output")
  } catch ProviderError.provider(_, let message) {
    #expect(message == "Cannot assist with that request.")
  }

  let streamRefusal = """
    event: message_start
    data: {"type":"message_start","message":{"id":"msg_ref3","model":"claude-sonnet-5-5","usage":{"input_tokens":10,"output_tokens":0}}}

    event: content_block_delta
    data: {"type":"content_block_delta","index":0,"delta":{"type":"thinking_delta","thinking":"Evaluating request."}}

    event: message_delta
    data: {"type":"message_delta","delta":{"stop_reason":"refusal","stop_details":{"type":"refusal","explanation":"Blocked by safety policy."}},"usage":{"output_tokens":12}}

    event: message_stop
    data: {"type":"message_stop"}

    """
  let streamAdapter = AnthropicMessagesAdapter(
    definition: BuiltInProviders.anthropic,
    transport: NativeMockTransport(streamChunks: [Data(streamRefusal.utf8)])
  )
  do {
    for try await _ in streamAdapter.stream(
      request: .init(model: "claude-sonnet-5-5", messages: [.init(role: .user, content: "Test")]),
      account: nativeAccount("anthropic")
    ) {}
    Issue.record("Expected refusal error in stream even with thinking_delta")
  } catch ProviderError.midStreamProvider(let code, let message) {
    #expect(code == "refusal")
    #expect(message == "Blocked by safety policy.")
  }
}

@Test func anthropicStreamPreservesCacheUsageAndServerToolChargesAcrossPartialMessageDelta() async throws {
  let stream = """
    event: message_start
    data: {"type":"message_start","message":{"id":"msg_cache","model":"claude-sonnet-5-5","usage":{"input_tokens":50,"output_tokens":1,"cache_creation_input_tokens":2000,"cache_read_input_tokens":1000,"cache_creation":{"ephemeral_1h_input_tokens":500},"server_tool_use":{"web_search_requests":1,"future_null":null}}}}

    event: content_block_delta
    data: {"type":"content_block_delta","index":0,"delta":{"type":"text_delta","text":"Done"}}

    event: message_delta
    data: {"type":"message_delta","delta":{"stop_reason":"end_turn"},"usage":{"input_tokens":50,"output_tokens":40,"server_tool_use":{}}}

    event: message_stop
    data: {"type":"message_stop"}

    """
  let adapter = AnthropicMessagesAdapter(
    definition: BuiltInProviders.anthropic,
    transport: NativeMockTransport(streamChunks: [Data(stream.utf8)])
  )

  var completed: ProviderResponse?
  for try await event in adapter.stream(
    request: .init(model: "claude-sonnet-5-5", messages: [.init(role: .user, content: "Hi")]),
    account: nativeAccount("anthropic")
  ) {
    if case .completed(let response) = event { completed = response }
  }

  let usage = try #require(completed?.usage)
  #expect(usage.inputTokens == 3_050)
  #expect(usage.outputTokens == 40)
  #expect(usage.cachedInputTokens == 1_000)
  #expect(usage.cacheWriteTokens == 2_000)
  #expect(usage.longCacheWriteTokens == 500)
  #expect(usage.hasUnpricedCharges == true)
}

@Test func anthropicDefensiveDecodingHandlesEphemeral5mCacheWritesAndMessagelessStreamError() async throws {
  let fiveMinCache = Data(
    #"{"id":"msg_5m","model":"claude-sonnet-5-5","content":[{"type":"text","text":"OK"}],"stop_reason":"end_turn","usage":{"input_tokens":100,"output_tokens":10,"cache_creation_input_tokens":30,"cache_creation":{"ephemeral_5m_input_tokens":30}}}"#.utf8
  )
  let cacheAdapter = AnthropicMessagesAdapter(
    definition: BuiltInProviders.anthropic,
    transport: NativeMockTransport(data: fiveMinCache)
  )
  let response = try await cacheAdapter.generate(
    request: .init(model: "claude-sonnet-5-5", messages: [.init(role: .user, content: "Hi")]),
    account: nativeAccount("anthropic")
  )
  #expect(response.usage?.inputTokens == 130)
  #expect(response.usage?.cacheWriteTokens == 30)
  #expect(response.usage?.longCacheWriteTokens == 0)

  let streamError = """
    event: error
    data: {"type":"error","error":{"type":"overloaded_error"}}

    """
  let errorAdapter = AnthropicMessagesAdapter(
    definition: BuiltInProviders.anthropic,
    transport: NativeMockTransport(streamChunks: [Data(streamError.utf8)])
  )
  do {
    for try await _ in errorAdapter.stream(
      request: .init(model: "claude-sonnet-5-5", messages: [.init(role: .user, content: "Hi")]),
      account: nativeAccount("anthropic")
    ) {}
    Issue.record("Expected midStreamProvider error")
  } catch ProviderError.midStreamProvider(let code, let message) {
    #expect(code == "overloaded_error")
    #expect(message == "Anthropic stream failed.")
  }
}

@Test func geminiTestConnectionAdaptsThinkingConfigAndMaxTokensPerModel() async throws {
  let okResponse = Data(
    #"{"responseId":"resp_probe","candidates":[{"content":{"role":"model","parts":[{"text":"OK"}]},"finishReason":"STOP"}]}"#.utf8
  )
  let transport = NativeMockTransport(data: okResponse)
  let adapter = GeminiGenerateContentAdapter(definition: BuiltInProviders.gemini, transport: transport)

  try await adapter.testConnection(account: nativeAccount("gemini"), model: "gemini-4-carbon")
  let g4Request = try #require(await transport.lastRequest())
  let g4Bytes = try #require(g4Request.httpBody)
  let g4Root = try #require(JSONDecoder.provider.decode(JSONValue.self, from: g4Bytes).objectValue)
  let g4Generation = try #require(g4Root["generationConfig"]?.objectValue)
  let g4Thinking = try #require(g4Generation["thinkingConfig"]?.objectValue)
  #expect(g4Generation["maxOutputTokens"] == .number(1_024))
  #expect(g4Thinking["thinkingLevel"] == .string("low"))
  #expect(g4Thinking["includeThoughts"] == .bool(false))

  try await adapter.testConnection(account: nativeAccount("gemini"), model: "gemini-3.6-flash")
  let g36Request = try #require(await transport.lastRequest())
  let g36Bytes = try #require(g36Request.httpBody)
  let g36Root = try #require(JSONDecoder.provider.decode(JSONValue.self, from: g36Bytes).objectValue)
  let g36Generation = try #require(g36Root["generationConfig"]?.objectValue)
  let g36Thinking = try #require(g36Generation["thinkingConfig"]?.objectValue)
  #expect(g36Generation["maxOutputTokens"] == .number(1_024))
  #expect(g36Thinking["thinkingLevel"] == .string("minimal"))
  #expect(g36Thinking["includeThoughts"] == .bool(false))

  try await adapter.testConnection(account: nativeAccount("gemini"), model: "gemini-2.5-pro")
  let pro25Request = try #require(await transport.lastRequest())
  let pro25Bytes = try #require(pro25Request.httpBody)
  let pro25Root = try #require(JSONDecoder.provider.decode(JSONValue.self, from: pro25Bytes).objectValue)
  let pro25Generation = try #require(pro25Root["generationConfig"]?.objectValue)
  let pro25Thinking = try #require(pro25Generation["thinkingConfig"]?.objectValue)
  #expect(pro25Generation["maxOutputTokens"] == .number(512))
  #expect(pro25Thinking["thinkingBudget"] == .number(128))
  #expect(pro25Thinking["includeThoughts"] == .bool(false))

  try await adapter.testConnection(account: nativeAccount("gemini"), model: "gemini-2.5-flash")
  let flash25Request = try #require(await transport.lastRequest())
  let flash25Bytes = try #require(flash25Request.httpBody)
  let flash25Root = try #require(JSONDecoder.provider.decode(JSONValue.self, from: flash25Bytes).objectValue)
  let flash25Generation = try #require(flash25Root["generationConfig"]?.objectValue)
  let flash25Thinking = try #require(flash25Generation["thinkingConfig"]?.objectValue)
  #expect(flash25Generation["maxOutputTokens"] == .number(64))
  #expect(flash25Thinking["thinkingBudget"] == .number(0))

  try await adapter.testConnection(account: nativeAccount("gemini"), model: "gemini-2.0-flash")
  let flash20Request = try #require(await transport.lastRequest())
  let flash20Bytes = try #require(flash20Request.httpBody)
  let flash20Root = try #require(JSONDecoder.provider.decode(JSONValue.self, from: flash20Bytes).objectValue)
  let flash20Generation = try #require(flash20Root["generationConfig"]?.objectValue)
  #expect(flash20Generation["maxOutputTokens"] == .number(64))
  #expect(flash20Generation["thinkingConfig"] == nil)

  try await adapter.testConnection(account: nativeAccount("gemini"), model: "gemini-future-unknown")
  let futureRequest = try #require(await transport.lastRequest())
  let futureBytes = try #require(futureRequest.httpBody)
  let futureRoot = try #require(JSONDecoder.provider.decode(JSONValue.self, from: futureBytes).objectValue)
  let futureGeneration = try #require(futureRoot["generationConfig"]?.objectValue)
  #expect(futureGeneration["maxOutputTokens"] == .number(1_024))
  #expect(futureGeneration["thinkingConfig"] == nil)
}

@Test func geminiMapsHTTP400InvalidAPIKeyToAuthenticationFailed() async throws {
  let invalidKeyBody = Data(
    """
    {"error":{"code":400,"message":"API key not valid. Please pass a valid API key.","status":"INVALID_ARGUMENT","details":[{"@type":"type.googleapis.com/google.rpc.ErrorInfo","reason":"API_KEY_INVALID","domain":"googleapis.com"}]}}
    """.utf8
  )
  let invalidKeyAdapter = GeminiGenerateContentAdapter(
    definition: BuiltInProviders.gemini,
    transport: NativeMockTransport(data: invalidKeyBody, statusCode: 400)
  )
  do {
    _ = try await invalidKeyAdapter.generate(
      request: .init(model: "gemini-4-carbon", messages: [.init(role: .user, content: "Hi")]),
      account: nativeAccount("gemini")
    )
    Issue.record("Expected authenticationFailed for HTTP 400 API_KEY_INVALID")
  } catch ProviderError.authenticationFailed {
    // Expected
  }

  let other400Body = Data(
    #"{"error":{"code":400,"message":"Request contains an invalid argument.","status":"INVALID_ARGUMENT"}}"#.utf8
  )
  let other400Adapter = GeminiGenerateContentAdapter(
    definition: BuiltInProviders.gemini,
    transport: NativeMockTransport(data: other400Body, statusCode: 400)
  )
  do {
    _ = try await other400Adapter.generate(
      request: .init(model: "gemini-4-carbon", messages: [.init(role: .user, content: "Hi")]),
      account: nativeAccount("gemini")
    )
    Issue.record("Expected provider(status: 400) for non-auth INVALID_ARGUMENT")
  } catch ProviderError.provider(let status, let message) {
    #expect(status == 400)
    #expect(message == "Request contains an invalid argument.")
  }

  let messagelessStreamError = "data: {\"error\":{\"status\":\"INTERNAL\"}}\n\n"
  let streamErrorAdapter = GeminiGenerateContentAdapter(
    definition: BuiltInProviders.gemini,
    transport: NativeMockTransport(streamChunks: [Data(messagelessStreamError.utf8)])
  )
  do {
    for try await _ in streamErrorAdapter.stream(
      request: .init(model: "gemini-4-carbon", messages: [.init(role: .user, content: "Hi")]),
      account: nativeAccount("gemini")
    ) {}
    Issue.record("Expected midStreamProvider for messageless Gemini stream error")
  } catch ProviderError.midStreamProvider(let code, let message) {
    #expect(code == "INTERNAL")
    #expect(message.contains("INTERNAL"))
  }
}

@Test func geminiSurfacesCandidateStopReasonsEvenAfterThinkingInGenerateAndStream() async throws {
  let safetyAfterThinking = Data(
    """
    {"responseId":"resp_safety","candidates":[{"content":{"role":"model","parts":[{"text":"Checking policy.","thought":true}]},"finishReason":"SAFETY","finishMessage":"Blocked due to safety policy."}]}
    """.utf8
  )
  let safetyAdapter = GeminiGenerateContentAdapter(
    definition: BuiltInProviders.gemini,
    transport: NativeMockTransport(data: safetyAfterThinking)
  )
  do {
    _ = try await safetyAdapter.generate(
      request: .init(model: "gemini-4-carbon", messages: [.init(role: .user, content: "Test")]),
      account: nativeAccount("gemini")
    )
    Issue.record("Expected SAFETY stop error even when thought summary preceded it")
  } catch ProviderError.provider(_, let message) {
    #expect(message.contains("SAFETY"))
    #expect(message.contains("Blocked due to safety policy."))
  }

  let maxTokensEmpty = Data(
    """
    {"responseId":"resp_max","candidates":[{"content":{"role":"model","parts":[]},"finishReason":"MAX_TOKENS"}]}
    """.utf8
  )
  let maxTokensAdapter = GeminiGenerateContentAdapter(
    definition: BuiltInProviders.gemini,
    transport: NativeMockTransport(data: maxTokensEmpty)
  )
  do {
    _ = try await maxTokensAdapter.generate(
      request: .init(model: "gemini-4-carbon", messages: [.init(role: .user, content: "Test")]),
      account: nativeAccount("gemini")
    )
    Issue.record("Expected MAX_TOKENS stop error instead of generic emptyOutput")
  } catch ProviderError.provider(_, let message) {
    #expect(message.contains("maximum output token limit"))
  }

  let malformedToolStream = """
    data: {"responseId":"resp_tool_err","candidates":[{"content":{"parts":[{"text":"Planning tool call.","thought":true}]}}]}

    data: {"responseId":"resp_tool_err","candidates":[{"finishReason":"MALFORMED_FUNCTION_CALL","finishMessage":"Invalid JSON arguments."}]}

    """
  let malformedToolAdapter = GeminiGenerateContentAdapter(
    definition: BuiltInProviders.gemini,
    transport: NativeMockTransport(streamChunks: [Data(malformedToolStream.utf8)])
  )
  do {
    for try await _ in malformedToolAdapter.stream(
      request: .init(model: "gemini-4-carbon", messages: [.init(role: .user, content: "Test")]),
      account: nativeAccount("gemini")
    ) {}
    Issue.record("Expected midStreamProvider for MALFORMED_FUNCTION_CALL")
  } catch ProviderError.midStreamProvider(let code, let message) {
    #expect(code == "MALFORMED_FUNCTION_CALL")
    #expect(message.contains("Invalid JSON arguments."))
  }

  let partialMaxTokensStream = """
    data: {"responseId":"resp_partial","candidates":[{"content":{"parts":[{"text":"Partial answer"}]},"finishReason":"MAX_TOKENS"}]}

    """
  let partialAdapter = GeminiGenerateContentAdapter(
    definition: BuiltInProviders.gemini,
    transport: NativeMockTransport(streamChunks: [Data(partialMaxTokensStream.utf8)])
  )
  var completed: ProviderResponse?
  for try await event in partialAdapter.stream(
    request: .init(model: "gemini-4-carbon", messages: [.init(role: .user, content: "Test")]),
    account: nativeAccount("gemini")
  ) {
    if case .completed(let response) = event { completed = response }
  }
  let response = try #require(completed)
  #expect(response.text == "Partial answer")
  #expect(response.finishReason == "MAX_TOKENS")
}

@Test func geminiModelDiscoveryExcludesNonChatModels() async throws {
  let payload = Data(
    """
    {"models":[
      {"name":"models/gemini-helium","displayName":"Gemini Helium","supportedGenerationMethods":["generateContent"],"thinking":true},
      {"name":"models/gemini-4-carbon","displayName":"Gemini 4 Carbon","supportedGenerationMethods":["generateContent"],"thinking":true},
      {"name":"models/gemini-2.5-flash","displayName":"Gemini 2.5 Flash","supportedGenerationMethods":["generateContent"],"thinking":true},
      {"name":"models/gemini-decision-2","displayName":"Gemini Decision 2","supportedGenerationMethods":["generateContent"]},
      {"name":"models/gemini-2.5-flash-preview-tts","displayName":"Gemini 2.5 Flash TTS","supportedGenerationMethods":["generateContent"]},
      {"name":"models/gemini-2.5-flash-image","displayName":"Gemini 2.5 Flash Image","supportedGenerationMethods":["generateContent"]},
      {"name":"models/nano-banana-pro-preview","displayName":"Nano Banana Pro","supportedGenerationMethods":["generateContent"]},
      {"name":"models/gemini-2.5-flash-native-audio-preview","displayName":"Gemini Native Audio","supportedGenerationMethods":["generateContent"]},
      {"name":"models/gemini-live-2.5-flash","displayName":"Gemini Live","supportedGenerationMethods":["generateContent"]},
      {"name":"models/gemini-robotics-er-1.5-preview","displayName":"Gemini Robotics","supportedGenerationMethods":["generateContent"]},
      {"name":"models/gemini-2.5-computer-use-preview","displayName":"Gemini Computer Use","supportedGenerationMethods":["generateContent"]},
      {"name":"models/deep-research-pro-preview","displayName":"Deep Research Pro","supportedGenerationMethods":["generateContent"]},
      {"name":"models/aqa","displayName":"AQA","supportedGenerationMethods":["generateContent"]}
    ]}
    """.utf8
  )
  let adapter = GeminiGenerateContentAdapter(
    definition: BuiltInProviders.gemini,
    transport: NativeMockTransport(data: payload)
  )
  let models = try await adapter.listModels(account: nativeAccount("gemini"))
  let ids = Set(models.map(\.id))

  #expect(ids.contains("gemini-helium"))
  let helium = try #require(models.first { $0.id == "gemini-helium" })
  #expect(helium.contextWindowKind == .combined)
  #expect(!helium.supportedParameters.contains("temperature"))
  #expect(ids.contains("gemini-4-carbon"))
  #expect(ids.contains("gemini-2.5-flash"))
  #expect(!ids.contains("gemini-decision-2"))
  #expect(!ids.contains("gemini-2.5-flash-preview-tts"))
  #expect(!ids.contains("gemini-2.5-flash-image"))
  #expect(!ids.contains("nano-banana-pro-preview"))
  #expect(!ids.contains("gemini-2.5-flash-native-audio-preview"))
  #expect(!ids.contains("gemini-live-2.5-flash"))
  #expect(!ids.contains("gemini-robotics-er-1.5-preview"))
  #expect(!ids.contains("gemini-2.5-computer-use-preview"))
  #expect(!ids.contains("deep-research-pro-preview"))
  #expect(!ids.contains("aqa"))
}

@Test func geminiCoalescesConsecutiveSameRoleMessages() throws {
  let adapter = GeminiGenerateContentAdapter(definition: BuiltInProviders.gemini)
  let call = ChatToolCall(
    id: "call_1",
    name: "get_weather",
    arguments: .object(["city": .string("Paris")])
  )
  let result = ChatToolResult(
    callID: "call_1",
    name: "get_weather",
    content: .object(["temp": .number(20)])
  )
  let body = adapter.requestBody(
    ProviderRequest(
      model: "gemini-4-carbon",
      messages: [
        .init(role: .user, content: "First"),
        .init(role: .user, content: "Second"),
        .init(role: .assistant, content: "", toolCalls: [call]),
        .init(role: .tool, content: "", toolResults: [result]),
        .init(role: .user, content: "Follow up"),
        .init(role: .assistant, content: "Part A"),
        .init(role: .assistant, content: "Part B"),
      ]
    )
  )

  guard case .array(let contents)? = body["contents"] else {
    Issue.record("Missing Gemini contents array")
    return
  }
  #expect(contents.count == 4)

  let turn0 = try #require(contents[0].objectValue)
  #expect(turn0["role"] == .string("user"))
  guard case .array(let parts0)? = turn0["parts"] else {
    Issue.record("Missing parts for turn 0")
    return
  }
  #expect(parts0 == [.object(["text": .string("First")]), .object(["text": .string("Second")])])

  let turn1 = try #require(contents[1].objectValue)
  #expect(turn1["role"] == .string("model"))

  let turn2 = try #require(contents[2].objectValue)
  #expect(turn2["role"] == .string("user"))
  guard case .array(let parts2)? = turn2["parts"] else {
    Issue.record("Missing parts for turn 2")
    return
  }
  #expect(parts2.count == 2)
  #expect(parts2[0].objectValue?["functionResponse"] != nil)
  #expect(parts2[1] == .object(["text": .string("Follow up")]))

  let turn3 = try #require(contents[3].objectValue)
  #expect(turn3["role"] == .string("model"))
  guard case .array(let parts3)? = turn3["parts"] else {
    Issue.record("Missing parts for turn 3")
    return
  }
  #expect(parts3 == [.object(["text": .string("Part A")]), .object(["text": .string("Part B")])])
}
