import Foundation
import Testing

@testable import BYOKchatProviderCore

#if canImport(FoundationNetworking)
  import FoundationNetworking
#endif

private actor OpenAIResponsesMockTransport: ProviderHTTPTransport {
  private var dataResponses: [ProviderHTTPResponse]
  private let streamResponse: ProviderHTTPByteStream
  private var requests: [URLRequest] = []

  init(
    dataResponses: [Data] = [],
    streamChunks: [Data] = [],
    statusCode: Int = 200,
    headers: [String: String] = [:]
  ) {
    self.dataResponses = dataResponses.map {
      ProviderHTTPResponse(statusCode: statusCode, headers: headers, data: $0)
    }
    self.streamResponse = ProviderHTTPByteStream(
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
    guard !dataResponses.isEmpty else { throw ProviderError.invalidResponse }
    return dataResponses.removeFirst()
  }

  func stream(for request: URLRequest) async throws -> ProviderHTTPByteStream {
    requests.append(request)
    return streamResponse
  }

  func request(at index: Int) -> URLRequest? {
    guard requests.indices.contains(index) else { return nil }
    return requests[index]
  }

  func lastRequest() -> URLRequest? { requests.last }
}

private func openAIResponsesAccount() -> ResolvedProviderAccount {
  ResolvedProviderAccount(
    kind: .openai,
    id: "openai-account",
    providerID: "openai",
    label: "OpenAI",
    apiKey: "secret"
  )
}

@Test func openAIResponsesMapsReasoningAttachmentsToolsAndUsage() async throws {
  let response = Data(
    """
    {"id":"resp_1","model":"gpt-5.6-sol","status":"completed","output":[{"id":"rs_1","type":"reasoning","encrypted_content":"opaque-reasoning","summary":[{"type":"summary_text","text":"Checked carefully."}]},{"id":"msg_1","type":"message","role":"assistant","content":[{"type":"output_text","text":"Done"}]}],"usage":{"input_tokens":10,"output_tokens":6,"input_tokens_details":{"cached_tokens":3},"output_tokens_details":{"reasoning_tokens":2}}}
    """.utf8
  )
  let transport = OpenAIResponsesMockTransport(
    dataResponses: [response], headers: ["x-request-id": "req_1"])
  let adapter = OpenAIResponsesAdapter(
    definition: BuiltInProviders.openAI,
    transport: transport
  )
  let image = ChatAttachment(
    kind: .image,
    filename: "photo.png",
    mimeType: "image/png",
    data: Data([0x01, 0x02])
  )
  let file = ChatAttachment(
    kind: .file,
    filename: "notes.pdf",
    mimeType: "application/pdf",
    data: Data([0x03, 0x04])
  )
  let tool = ChatToolDefinition(
    name: "lookup_weather",
    description: "Look up weather",
    inputSchema: .object([
      "type": .string("object"),
      "properties": .object(["city": .object(["type": .string("string")])]),
    ])
  )

  let result = try await adapter.generate(
    request: ProviderRequest(
      model: "gpt-5.6-sol",
      messages: [
        .init(role: .system, content: "Be concise."),
        .init(role: .user, content: "Check this.", attachments: [image, file]),
      ],
      options: .init(
        temperature: 0.7,
        topP: 0.9,
        maxOutputTokens: 512,
        reasoning: .init(enabled: true, effort: .max)
      ),
      tools: [tool]
    ),
    account: openAIResponsesAccount()
  )

  #expect(result.text == "Done")
  #expect(result.reasoning == "Checked carefully.")
  #expect(result.usage?.inputTokens == 10)
  #expect(result.usage?.outputTokens == 6)
  #expect(result.usage?.cachedInputTokens == 3)
  #expect(result.usage?.reasoningTokens == 2)
  #expect(result.metadata["requestID"] == "req_1")
  #expect(result.toolContinuation?.apiFamily == .openAIResponses)

  let recorded = await transport.lastRequest()
  let request = try #require(recorded)
  #expect(request.url?.path == "/v1/responses")
  #expect(request.value(forHTTPHeaderField: "Authorization") == "Bearer secret")

  let body = try #require(request.httpBody)
  let decoded = try JSONDecoder.provider.decode(JSONValue.self, from: body)
  guard case .object(let root) = decoded else {
    Issue.record("Expected Responses object body")
    return
  }
  #expect(root["model"] == .string("gpt-5.6-sol"))
  #expect(root["store"] == .bool(false))
  #expect(root["stream"] == .bool(false))
  #expect(root["max_output_tokens"] == .number(512))
  #expect(root["temperature"] == nil)
  #expect(root["top_p"] == nil)
  #expect(root["include"] == .array([.string("reasoning.encrypted_content")]))

  guard case .object(let reasoning)? = root["reasoning"] else {
    Issue.record("Missing OpenAI reasoning config")
    return
  }
  #expect(reasoning["effort"] == .string("max"))
  #expect(reasoning["summary"] == .string("auto"))

  guard case .array(let tools)? = root["tools"], case .object(let encodedTool) = tools.first else {
    Issue.record("Missing Responses tool")
    return
  }
  #expect(encodedTool["type"] == .string("function"))
  #expect(encodedTool["name"] == .string("lookup_weather"))
  #expect(encodedTool["strict"] == .bool(false))

  guard case .array(let input)? = root["input"], input.count == 2,
    case .object(let userMessage) = input[1],
    case .array(let parts)? = userMessage["content"]
  else {
    Issue.record("Missing Responses input")
    return
  }
  #expect(parts.contains { part in
    guard case .object(let value) = part else { return false }
    return value["type"] == .string("input_image")
  })
  #expect(parts.contains { part in
    guard case .object(let value) = part else { return false }
    return value["type"] == .string("input_file")
      && value["filename"] == .string("notes.pdf")
  })
}

@Test func openAIResponsesReplaysRawOutputForToolContinuation() async throws {
  let toolResponse = Data(
    """
    {"id":"resp_tool","model":"gpt-5.6-sol","status":"completed","output":[{"id":"rs_tool","type":"reasoning","encrypted_content":"encrypted-state","summary":[]},{"id":"fc_1","type":"function_call","call_id":"call_1","name":"lookup_weather","arguments":"{\\\"city\\\":\\\"Hanoi\\\"}"}],"usage":{"input_tokens":5,"output_tokens":3}}
    """.utf8
  )
  let finalResponse = Data(
    """
    {"id":"resp_final","model":"gpt-5.6-sol","status":"completed","output":[{"id":"msg_final","type":"message","role":"assistant","content":[{"type":"output_text","text":"Sunny"}]}],"usage":{"input_tokens":8,"output_tokens":2}}
    """.utf8
  )
  let transport = OpenAIResponsesMockTransport(dataResponses: [toolResponse, finalResponse])
  let adapter = OpenAIResponsesAdapter(
    definition: BuiltInProviders.openAI,
    transport: transport
  )
  let account = openAIResponsesAccount()
  let tool = ChatToolDefinition(name: "lookup_weather", description: "Look up weather")

  let first = try await adapter.generate(
    request: ProviderRequest(
      model: "gpt-5.6-sol",
      messages: [.init(role: .user, content: "Weather in Hanoi?")],
      tools: [tool]
    ),
    account: account
  )
  let call = try #require(first.toolCalls.first)
  let continuation = try #require(first.toolContinuation)
  #expect(call.id == "call_1")
  #expect(call.name == "lookup_weather")
  #expect(call.arguments == .object(["city": .string("Hanoi")]))

  let second = try await adapter.generate(
    request: ProviderRequest(
      model: "gpt-5.6-sol",
      messages: [
        .init(role: .user, content: "Weather in Hanoi?"),
        .init(
          role: .assistant,
          content: "",
          toolCalls: first.toolCalls,
          toolContinuation: continuation
        ),
        .init(
          role: .tool,
          content: "",
          toolResults: [
            .init(
              callID: "call_1",
              name: "lookup_weather",
              content: .object(["condition": .string("sunny")])
            )
          ]
        ),
      ],
      tools: [tool]
    ),
    account: account
  )
  #expect(second.text == "Sunny")

  let recorded = await transport.request(at: 1)
  let request = try #require(recorded)
  let body = try #require(request.httpBody)
  let decoded = try JSONDecoder.provider.decode(JSONValue.self, from: body)
  guard case .object(let root) = decoded, case .array(let input)? = root["input"] else {
    Issue.record("Missing continuation input")
    return
  }
  #expect(input.contains { item in
    guard case .object(let value) = item else { return false }
    return value["type"] == .string("reasoning")
      && value["encrypted_content"] == .string("encrypted-state")
  })
  #expect(input.contains { item in
    guard case .object(let value) = item else { return false }
    return value["type"] == .string("function_call")
      && value["call_id"] == .string("call_1")
  })
  #expect(input.contains { item in
    guard case .object(let value) = item else { return false }
    return value["type"] == .string("function_call_output")
      && value["call_id"] == .string("call_1")
  })
}

@Test func openAIResponsesContinuationSurvivesCompletedConversationHistory() throws {
  let rawOutput: JSONValue = .array([
    .object([
      "id": .string("rs_history"),
      "type": .string("reasoning"),
      "encrypted_content": .string("opaque-history"),
      "summary": .array([]),
    ]),
    .object([
      "id": .string("msg_history"),
      "type": .string("message"),
      "role": .string("assistant"),
      "content": .array([
        .object(["type": .string("output_text"), "text": .string("First answer")])
      ]),
    ]),
  ])
  let response = ProviderResponse(
    text: "First answer",
    providerID: "openai",
    accountID: "openai-account",
    modelID: "gpt-5.6-sol",
    toolContinuation: .init(apiFamily: .openAIResponses, payload: rawOutput)
  )
  let historicalAssistant = ChatMessage(
    role: .assistant,
    content: response.text,
    status: .complete,
    providerID: "openai",
    accountID: "openai-account",
    modelID: "gpt-5.6-sol",
    providerContinuation: response.toolContinuation,
    metadata: response.metadata
  )
  let conversation = ChatConversation(
    providerID: "openai",
    accountID: "openai-account",
    modelID: "gpt-5.6-sol",
    messages: [
      ChatMessage(role: .user, content: "First question", status: .complete),
      historicalAssistant,
      ChatMessage(role: .user, content: "Follow up", status: .complete),
    ]
  )

  let context = try ChatContextBuilder.build(conversation: conversation, contextWindow: nil)
  let replayed = try #require(context.messages.first { $0.role == .assistant })
  #expect(replayed.toolContinuation?.apiFamily == .openAIResponses)
  #expect(replayed.toolContinuation?.payload == rawOutput)

  let compact = ConversationIndexMessage(message: historicalAssistant)
  #expect(compact.summaryMessage.providerContinuation == nil)
}

@Test func openAIResponsesStreamingSeparatesReasoningTextUsageAndCompletion() async throws {
  let stream = """
    event: response.reasoning_summary_text.delta
    data: {"type":"response.reasoning_summary_text.delta","delta":"Plan "}

    event: response.output_text.delta
    data: {"type":"response.output_text.delta","delta":"Done"}

    event: response.completed
    data: {"type":"response.completed","response":{"id":"resp_stream","model":"gpt-5.6-sol","status":"completed","output":[{"id":"rs_stream","type":"reasoning","encrypted_content":"opaque","summary":[{"type":"summary_text","text":"Plan "}]},{"id":"msg_stream","type":"message","role":"assistant","content":[{"type":"output_text","text":"Done"}]}],"usage":{"input_tokens":7,"output_tokens":4,"output_tokens_details":{"reasoning_tokens":2}}}}

    """
  let transport = OpenAIResponsesMockTransport(streamChunks: [Data(stream.utf8)])
  let adapter = OpenAIResponsesAdapter(
    definition: BuiltInProviders.openAI,
    transport: transport
  )

  var events: [ProviderStreamEvent] = []
  for try await event in adapter.stream(
    request: ProviderRequest(
      model: "gpt-5.6-sol",
      messages: [.init(role: .user, content: "Hello")],
      options: .init(reasoning: .init(enabled: true, effort: .high))
    ),
    account: openAIResponsesAccount()
  ) {
    events.append(event)
  }

  #expect(events.contains(.reasoningDelta("Plan ")))
  #expect(events.contains(.textDelta("Done")))
  #expect(events.contains(.usage(.init(inputTokens: 7, outputTokens: 4, reasoningTokens: 2))))
  guard case .completed(let final) = events.last else {
    Issue.record("Missing OpenAI completion")
    return
  }
  #expect(final.text == "Done")
  #expect(final.reasoning == "Plan ")
  #expect(final.toolContinuation?.apiFamily == .openAIResponses)
}

@Test func openAIResponsesEncodesFallbackAssistantHistoryWithOutputTextAndOmitsIncludeForNonReasoningModels()
  async throws
{
  let response = Data(
    """
    {"id":"resp_41","model":"gpt-4.1-mini","status":"completed","output":[{"id":"msg_41","type":"message","role":"assistant","content":[{"type":"output_text","text":"Continued"}]}],"usage":{"input_tokens":12,"output_tokens":4}}
    """.utf8
  )
  let transport = OpenAIResponsesMockTransport(dataResponses: [response])
  let adapter = OpenAIResponsesAdapter(
    definition: BuiltInProviders.openAI,
    transport: transport
  )
  let spreadsheet = ChatAttachment(
    kind: .file,
    filename: "report.xlsx",
    mimeType: "application/vnd.openxmlformats-officedocument.spreadsheetml.sheet",
    data: Data([0x50, 0x4B, 0x03, 0x04])
  )

  let result = try await adapter.generate(
    request: ProviderRequest(
      model: "gpt-4.1-mini",
      messages: [
        .init(role: .user, content: "First question", attachments: [spreadsheet]),
        .init(role: .assistant, content: "Answer from another model"),
        .init(role: .user, content: "Follow up"),
      ],
      options: .init(temperature: 0.3, topP: 0.9)
    ),
    account: openAIResponsesAccount()
  )
  #expect(result.text == "Continued")

  let recorded = try #require(await transport.lastRequest())
  let body = try #require(recorded.httpBody)
  let decoded = try JSONDecoder.provider.decode(JSONValue.self, from: body)
  guard case .object(let root) = decoded else {
    Issue.record("Expected Responses request object")
    return
  }
  #expect(root["include"] == nil)
  #expect(root["reasoning"] == nil)
  #expect(root["temperature"] == .number(0.3))
  #expect(root["top_p"] == .number(0.9))

  guard case .array(let input)? = root["input"], input.count == 3,
    case .object(let firstUser) = input[0],
    case .array(let userParts)? = firstUser["content"],
    case .object(let assistantMsg) = input[1],
    case .array(let assistantParts)? = assistantMsg["content"],
    case .object(let assistantPart) = assistantParts.first
  else {
    Issue.record("Missing encoded input messages")
    return
  }

  #expect(assistantMsg["role"] == .string("assistant"))
  #expect(assistantPart["type"] == .string("output_text"))
  #expect(assistantPart["text"] == .string("Answer from another model"))

  let filePart = try #require(
    userParts.first { part in
      guard case .object(let value) = part else { return false }
      return value["type"] == .string("input_file")
    })
  if case .object(let fileObject) = filePart {
    #expect(fileObject["filename"] == .string("report.xlsx"))
    #expect(fileObject["detail"] == nil)
  }
}

@Test func openAIResponsesSeparatesMultiPartReasoningSummariesAndHandlesIncompleteAndCancelled()
  async throws
{
  let multiPartResponse = Data(
    """
    {"id":"resp_multi","model":"gpt-6.2-astra","status":"completed","output":[{"id":"rs_1","type":"reasoning","encrypted_content":"opaque","summary":[{"type":"summary_text","text":"First step."},{"type":"summary_text","text":"Second step."}]},{"id":"msg_1","type":"message","role":"assistant","content":[{"type":"output_text","text":"Final"}]}],"usage":{"input_tokens":100,"output_tokens":20,"input_tokens_details":{"cached_tokens":10,"cache_write_tokens":40,"cache_write_tokens_details":{"ttl_30m_tokens":30,"ttl_12h_tokens":10}},"output_tokens_details":{"reasoning_tokens":8}}}
    """.utf8
  )
  let blockedResponse = Data(
    """
    {"id":"resp_blocked","model":"gpt-6.2-astra","status":"incomplete","incomplete_details":{"reason":"content_filter"},"output":[]}
    """.utf8
  )
  let maxTokensResponse = Data(
    """
    {"id":"resp_max","model":"gpt-6.2-astra","status":"incomplete","incomplete_details":{"reason":"max_output_tokens"},"output":[{"id":"rs_max","type":"reasoning","encrypted_content":"opaque","summary":[]}]}
    """.utf8
  )
  let transport = OpenAIResponsesMockTransport(
    dataResponses: [multiPartResponse, blockedResponse, maxTokensResponse]
  )
  let adapter = OpenAIResponsesAdapter(
    definition: BuiltInProviders.openAI,
    transport: transport
  )
  let account = openAIResponsesAccount()

  let multi = try await adapter.generate(
    request: ProviderRequest(model: "gpt-6.2-astra", messages: [.init(role: .user, content: "Hi")]),
    account: account
  )
  #expect(multi.reasoning == "First step.\n\nSecond step.")
  #expect(multi.usage?.cacheWriteTokens == 40)
  #expect(multi.usage?.longCacheWriteTokens == 10)

  do {
    _ = try await adapter.generate(
      request: ProviderRequest(model: "gpt-6.2-astra", messages: [.init(role: .user, content: "Hi")]),
      account: account
    )
    Issue.record("Expected content_filter incomplete error")
  } catch ProviderError.provider(_, let message) {
    #expect(message.lowercased().contains("content filtering"))
  }

  do {
    _ = try await adapter.generate(
      request: ProviderRequest(model: "gpt-6.2-astra", messages: [.init(role: .user, content: "Hi")]),
      account: account
    )
    Issue.record("Expected max_output_tokens incomplete error")
  } catch ProviderError.provider(_, let message) {
    #expect(message.lowercased().contains("maximum output token"))
  }

  let cancelledStream = """
    event: response.reasoning_summary_part.added
    data: {"type":"response.reasoning_summary_part.added"}

    event: response.reasoning_summary_text.delta
    data: {"type":"response.reasoning_summary_text.delta","delta":"Part 1"}

    event: response.reasoning_summary_part.added
    data: {"type":"response.reasoning_summary_part.added"}

    event: response.reasoning_summary_text.delta
    data: {"type":"response.reasoning_summary_text.delta","delta":"Part 2"}

    event: response.cancelled
    data: {"type":"response.cancelled","response":{"id":"resp_cancel","status":"cancelled"}}

    """
  let streamTransport = OpenAIResponsesMockTransport(streamChunks: [Data(cancelledStream.utf8)])
  let streamAdapter = OpenAIResponsesAdapter(
    definition: BuiltInProviders.openAI,
    transport: streamTransport
  )

  var deltas: [String] = []
  do {
    for try await event in streamAdapter.stream(
      request: ProviderRequest(model: "gpt-6.2-astra", messages: [.init(role: .user, content: "Hi")]),
      account: account
    ) {
      if case .reasoningDelta(let delta) = event { deltas.append(delta) }
    }
    Issue.record("Expected mid-stream cancellation error")
  } catch ProviderError.midStreamProvider(let code, let message) {
    #expect(code == "cancelled")
    #expect(message.lowercased().contains("cancelled"))
  }
  #expect(deltas == ["Part 1", "\n\n", "Part 2"])
}

@Test func openAIResponsesForwardsPromptCacheKeyWhenProvided() async throws {
  let okResponse = Data(
    #"{"id":"resp_cache","model":"gpt-6.2-sol","status":"completed","output":[{"type":"message","role":"assistant","content":[{"type":"output_text","text":"OK"}]}],"usage":{"input_tokens":10,"output_tokens":2}}"#
      .utf8
  )
  let transport = OpenAIResponsesMockTransport(dataResponses: [okResponse, okResponse])
  let adapter = OpenAIResponsesAdapter(
    definition: BuiltInProviders.openAI,
    transport: transport
  )
  let account = openAIResponsesAccount()

  _ = try await adapter.generate(
    request: ProviderRequest(
      model: "gpt-6.2-sol",
      messages: [.init(role: .user, content: "Hi")],
      promptCacheKey: "byokchat:conv-123"
    ),
    account: account
  )
  _ = try await adapter.generate(
    request: ProviderRequest(
      model: "gpt-6.2-sol",
      messages: [.init(role: .user, content: "Hi")]
    ),
    account: account
  )

  let firstBody = try #require(await transport.request(at: 0)?.httpBody)
  let firstJSON = try JSONDecoder.provider.decode(JSONValue.self, from: firstBody)
  guard case .object(let firstRoot) = firstJSON else {
    Issue.record("Expected JSON object body")
    return
  }
  #expect(firstRoot["prompt_cache_key"] == .string("byokchat:conv-123"))

  let secondBody = try #require(await transport.request(at: 1)?.httpBody)
  let secondJSON = try JSONDecoder.provider.decode(JSONValue.self, from: secondBody)
  guard case .object(let secondRoot) = secondJSON else {
    Issue.record("Expected JSON object body")
    return
  }
  #expect(secondRoot["prompt_cache_key"] == nil)
}

@Test func openAIResponsesSurfacesIncompleteErrorsEvenWhenReasoningSummaryExists() async throws {
  let maxTokensWithSummary = Data(
    """
    {"id":"resp_inc_1","model":"gpt-6.2-astra","status":"incomplete","incomplete_details":{"reason":"max_output_tokens"},"output":[{"id":"rs_1","type":"reasoning","encrypted_content":"opaque","summary":[{"type":"summary_text","text":"Still thinking..."}]}]}
    """.utf8
  )
  let transport = OpenAIResponsesMockTransport(dataResponses: [maxTokensWithSummary])
  let adapter = OpenAIResponsesAdapter(definition: BuiltInProviders.openAI, transport: transport)

  do {
    _ = try await adapter.generate(
      request: ProviderRequest(model: "gpt-6.2-astra", messages: [.init(role: .user, content: "Hi")]),
      account: openAIResponsesAccount()
    )
    Issue.record("Expected incomplete error even when reasoning summary is present")
  } catch ProviderError.provider(_, let message) {
    #expect(message.lowercased().contains("maximum output token"))
  }

  let filteredStream = """
    event: response.reasoning_summary_text.delta
    data: {"type":"response.reasoning_summary_text.delta","delta":"Checking policy."}

    event: response.incomplete
    data: {"type":"response.incomplete","response":{"id":"resp_inc_2","model":"gpt-6.2-astra","status":"incomplete","incomplete_details":{"reason":"content_filter"},"output":[{"id":"rs_2","type":"reasoning","encrypted_content":"opaque","summary":[{"type":"summary_text","text":"Checking policy."}]}]}}

    """
  let streamAdapter = OpenAIResponsesAdapter(
    definition: BuiltInProviders.openAI,
    transport: OpenAIResponsesMockTransport(streamChunks: [Data(filteredStream.utf8)])
  )
  do {
    for try await _ in streamAdapter.stream(
      request: ProviderRequest(model: "gpt-6.2-astra", messages: [.init(role: .user, content: "Hi")]),
      account: openAIResponsesAccount()
    ) {}
    Issue.record("Expected midStreamProvider content_filter error")
  } catch ProviderError.midStreamProvider(let code, let message) {
    #expect(code == "content_filter")
    #expect(message.lowercased().contains("content filtering"))
  }
}

@Test func openAIResponsesSanitizesUnencryptedAndTrailingReasoningInContinuation() async throws {
  let unencryptedResponse = Data(
    """
    {"id":"resp_unenc","model":"gpt-7-preview","status":"completed","output":[{"id":"rs_no_enc","type":"reasoning","summary":[{"type":"summary_text","text":"Thought"}]},{"id":"msg_1","type":"message","role":"assistant","content":[{"type":"output_text","text":"Hello"}]},{"id":"rs_trailing","type":"reasoning","encrypted_content":"opaque","summary":[]}],"usage":{"input_tokens":10,"output_tokens":5}}
    """.utf8
  )
  let followUpResponse = Data(
    """
    {"id":"resp_2","model":"gpt-7-preview","status":"completed","output":[{"id":"msg_2","type":"message","role":"assistant","content":[{"type":"output_text","text":"World"}]}],"usage":{"input_tokens":12,"output_tokens":3}}
    """.utf8
  )
  let transport = OpenAIResponsesMockTransport(dataResponses: [unencryptedResponse, followUpResponse])
  let adapter = OpenAIResponsesAdapter(definition: BuiltInProviders.openAI, transport: transport)
  let account = openAIResponsesAccount()

  let first = try await adapter.generate(
    request: ProviderRequest(model: "gpt-7-preview", messages: [.init(role: .user, content: "Hi")]),
    account: account
  )
  guard let continuation = first.toolContinuation, case .array(let savedItems) = continuation.payload else {
    Issue.record("Expected sanitized continuation payload")
    return
  }
  #expect(savedItems.count == 1)
  if case .object(let savedMessage) = savedItems[0] {
    #expect(savedMessage["type"] == .string("message"))
  } else {
    Issue.record("Expected message item in sanitized continuation")
  }

  // Even a legacy persisted continuation containing an unencrypted reasoning item is sanitized on replay.
  let legacyContinuation = ProviderToolContinuation(
    apiFamily: .openAIResponses,
    payload: .array([
      .object(["id": .string("rs_legacy"), "type": .string("reasoning"), "summary": .array([])]),
      .object([
        "id": .string("msg_legacy"),
        "type": .string("message"),
        "role": .string("assistant"),
        "content": .array([.object(["type": .string("output_text"), "text": .string("Hello")])]),
      ]),
    ])
  )
  _ = try await adapter.generate(
    request: ProviderRequest(
      model: "gpt-7-preview",
      messages: [
        .init(role: .user, content: "Hi"),
        .init(role: .assistant, content: "Hello", toolContinuation: legacyContinuation),
        .init(role: .user, content: "Next"),
      ]
    ),
    account: account
  )
  let secondBody = try #require(await transport.request(at: 1)?.httpBody)
  let secondRoot = try #require(JSONDecoder.provider.decode(JSONValue.self, from: secondBody).objectValue)
  guard case .array(let input)? = secondRoot["input"] else {
    Issue.record("Expected input array")
    return
  }
  #expect(input.contains { item in
    guard case .object(let obj) = item else { return false }
    return obj["type"] == .string("reasoning")
  } == false)
}

@Test func openAIResponsesHandlesEmptyToolArgumentsAndTtl30mOnlyCacheWrites() async throws {
  let response = Data(
    """
    {"id":"resp_tool_empty","model":"gpt-6.2-astra","status":"completed","output":[{"id":"fc_1","type":"function_call","call_id":"call_empty","name":"get_time","arguments":""}],"usage":{"input_tokens":100,"output_tokens":10,"input_tokens_details":{"cached_tokens":0,"cache_write_tokens":40,"cache_write_tokens_details":{"ttl_30m_tokens":40}}}}
    """.utf8
  )
  let adapter = OpenAIResponsesAdapter(
    definition: BuiltInProviders.openAI,
    transport: OpenAIResponsesMockTransport(dataResponses: [response])
  )

  let result = try await adapter.generate(
    request: ProviderRequest(
      model: "gpt-6.2-astra",
      messages: [.init(role: .user, content: "What time is it?")],
      tools: [ChatToolDefinition(name: "get_time", description: "Get current time")]
    ),
    account: openAIResponsesAccount()
  )

  let call = try #require(result.toolCalls.first)
  #expect(call.id == "call_empty")
  #expect(call.name == "get_time")
  #expect(call.arguments == .object([:]))
  #expect(result.usage?.cacheWriteTokens == 40)
  #expect(result.usage?.longCacheWriteTokens == 0)
}

@Test func customOpenAICompatibleResponsesWorksForRemoteAndLocalHostsWithoutOpenAIOnlyFields() async throws {
  let modelsPayload = Data(
    """
    {"object":"list","data":[{"id":"my-custom-deployment","object":"model"},{"id":"qwen3-local","object":"model"}]}
    """.utf8
  )
  let responsePayload = Data(
    """
    {"id":"resp_custom_1","model":"my-custom-deployment","status":"completed","output":[{"id":"msg_1","type":"message","role":"assistant","content":[{"type":"output_text","text":"Hello from custom responses"}]}],"usage":{"input_tokens":12,"output_tokens":6}}
    """.utf8
  )
  let localPayload = Data(
    """
    {"id":"resp_local_1","model":"qwen3-local","status":"completed","output":[{"id":"msg_2","type":"message","role":"assistant","content":[{"type":"output_text","text":"Hello local"}]}],"usage":{"input_tokens":8,"output_tokens":3}}
    """.utf8
  )

  let transport = OpenAIResponsesMockTransport(dataResponses: [
    modelsPayload, responsePayload, localPayload,
  ])
  let registry = try ProviderRegistry.builtIn()
  let workspace = ProviderWorkspaceStore(persistence: InMemoryProviderWorkspacePersistence())
  try await workspace.load()
  let manager = ProviderAccountManager(
    registry: registry, workspace: workspace, vault: InMemoryCredentialVault()
  )
  let runtime = ProviderRuntime(
    registry: registry, workspace: workspace, accounts: manager, transport: transport
  )

  // Remote HTTPS custom endpoint using Responses API with named header auth.
  let remote = try await manager.createAccount(
    kind: .openAICompatible,
    label: "Azure Foundry",
    credential: "azure-key",
    apiFamily: .openAIResponses,
    chatCompletionsPath: "/responses",
    modelsPath: "/models",
    authChoice: .header(name: "api-key"),
    baseURLOverride: URL(string: "https://foundry.example.test/openai/v1")!
  )
  #expect(remote.apiFamily == .openAIResponses)
  #expect(remote.definition.apiFamily == .openAIResponses)
  #expect(remote.definition.chatCompletionsPath == "/responses")

  let discovered = try await runtime.refreshModels(accountID: remote.id)
  // Custom Responses discovery must not filter out non-OpenAI model IDs.
  #expect(Set(discovered.map { $0.model.id.rawValue }) == ["my-custom-deployment", "qwen3-local"])

  let remoteReply = try await runtime.generate(
    request: ProviderRequest(
      model: "my-custom-deployment",
      messages: [
        .init(
          role: .user,
          content: "Summarize",
          attachments: [
            .init(
              kind: .file,
              filename: "doc.pdf",
              mimeType: "application/pdf",
              data: Data("%PDF-1.4".utf8)
            )
          ]
        )
      ],
      options: .init(temperature: 0.4, topP: 0.9, maxOutputTokens: 512),
      promptCacheKey: "conv-123"
    ),
    accountID: remote.id
  )
  #expect(remoteReply.text == "Hello from custom responses")

  let remoteReq = try #require(await transport.request(at: 1))
  #expect(remoteReq.url?.absoluteString == "https://foundry.example.test/openai/v1/responses")
  #expect(remoteReq.value(forHTTPHeaderField: "api-key") == "azure-key")
  let remoteBody = try #require(remoteReq.httpBody)
  let remoteRoot = try #require(
    JSONDecoder.provider.decode(JSONValue.self, from: remoteBody).objectValue
  )
  #expect(remoteRoot["max_output_tokens"] == .number(512))
  #expect(remoteRoot["temperature"] == .number(0.4))
  #expect(remoteRoot["top_p"] == .number(0.9))
  #expect(remoteRoot["include"] == nil)
  #expect(remoteRoot["prompt_cache_key"] == nil)

  // Local HTTP custom endpoint using Responses API without an API key (default Bearer auth).
  let local = try await manager.createAccount(
    kind: .openAICompatible,
    label: "Local vLLM Responses",
    credential: nil,
    apiFamily: .openAIResponses,
    chatCompletionsPath: nil,
    modelsPath: nil,
    authChoice: .bearer,
    baseURLOverride: URL(string: "http://localhost:8000/v1")!
  )
  #expect(local.definition.apiFamily == .openAIResponses)
  #expect(local.definition.chatCompletionsPath == "/responses")
  #expect(local.definition.allowsLocalHTTP)
  #expect(!local.definition.requiresCredential)

  let localReply = try await runtime.generate(
    request: ProviderRequest(
      model: "qwen3-local",
      messages: [.init(role: .user, content: "Ping")]
    ),
    accountID: local.id
  )
  #expect(localReply.text == "Hello local")
  let localReq = try #require(await transport.request(at: 2))
  #expect(localReq.url?.absoluteString == "http://localhost:8000/v1/responses")

  // Switching API family changes the pricing context.
  var switched = local
  switched.apiFamily = .openAIChatCompletions
  #expect(!local.hasSamePricingContext(as: switched))
}

@Test func customOpenAICompatibleDefaultsToChatCompletionsWhenAPIFamilyOmitted() throws {
  let account = ProviderAccount(
    kind: .openAICompatible,
    label: "Legacy Custom",
    baseURLOverride: URL(string: "https://proxy.example.test/v1")!
  )
  #expect(account.apiFamily == nil)
  #expect(account.definition.apiFamily == .openAIChatCompletions)
  #expect(account.definition.chatCompletionsPath == "/chat/completions")
}
