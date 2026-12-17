import Foundation
import Testing

@testable import BYOKchatProviderCore

#if canImport(FoundationNetworking)
  import FoundationNetworking
#endif

private actor WebSearchMockTransport: ProviderHTTPTransport {
  private var dataResponse: ProviderHTTPResponse
  private var streamResponse: ProviderHTTPByteStream
  private var requests: [URLRequest] = []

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

private func webSearchAccount(
  kind: ProviderKind,
  providerID: ProviderID
) -> ResolvedProviderAccount {
  ResolvedProviderAccount(
    kind: kind,
    id: ProviderAccountID(rawValue: "\(providerID.rawValue)-account"),
    providerID: providerID,
    label: kind.displayName,
    apiKey: "test-key"
  )
}

private func sampleFunctionTool() -> ChatToolDefinition {
  ChatToolDefinition(
    name: "lookup_weather",
    description: "Look up weather by city",
    inputSchema: .object([
      "type": .string("object"),
      "properties": .object(["city": .object(["type": .string("string")])]),
    ])
  )
}

@Test func webSearchCapabilitiesResolveAcrossSupportedAndUnsupportedProviders() {
  #expect(
    ModelCapabilityResolver.resolve(kind: .openai, modelID: "gpt-6.3-astra")[.webSearch]
      == .supported
  )
  #expect(
    ModelCapabilityResolver.resolve(kind: .openai, modelID: "gpt-image-1")[.webSearch]
      == .unsupported
  )
  #expect(
    ModelCapabilityResolver.resolve(kind: .anthropic, modelID: "claude-sonnet-5-5")[.webSearch]
      == .supported
  )
  #expect(
    ModelCapabilityResolver.resolve(kind: .anthropic, modelID: "claude-3-haiku-20240307")[.webSearch]
      == .unsupported
  )
  #expect(
    ModelCapabilityResolver.resolve(kind: .gemini, modelID: "gemini-2.5-flash")[.webSearch]
      == .supported
  )
  #expect(
    ModelCapabilityResolver.resolve(kind: .xAI, modelID: "grok-4.7")[.webSearch]
      == .supported
  )
  #expect(
    ModelCapabilityResolver.resolve(kind: .openRouter, modelID: "openai/gpt-5.2")[.webSearch]
      == .supported
  )
  #expect(
    ModelCapabilityResolver.resolve(kind: .deepSeek, modelID: "deepseek-flash")[.webSearch]
      == .supported
  )
  #expect(
    ModelCapabilityResolver.resolve(kind: .ollama, modelID: "llama3.3")[.webSearch]
      == .unsupported
  )
  #expect(
    ModelCapabilityResolver.resolve(kind: .together, modelID: "meta-llama/Llama-4")[.webSearch]
      == .unsupported
  )

  #expect(
    ModelCapabilityResolver.allowsWebSearchWithFunctionTools(
      kind: .gemini, modelID: "gemini-2.0-flash"
    ) == false
  )
  #expect(
    ModelCapabilityResolver.allowsWebSearchWithFunctionTools(
      kind: .gemini, modelID: "gemini-2.5-flash"
    ) == true
  )
  #expect(
    ModelCapabilityResolver.effectiveWebSearchOptions(
      WebSearchOptions(enabled: true),
      kind: .gemini,
      modelID: "gemini-2.0-flash",
      hasActiveClientTools: true
    ) == nil
  )
  #expect(
    ModelCapabilityResolver.webSearchToggleDescription(
      kind: .deepSeek,
      modelID: "deepseek-flash"
    ).contains("standard token usage")
  )
  #expect(
    ModelCapabilityResolver.webSearchToggleDescription(
      kind: .ollama,
      modelID: "llama3.3"
    ).contains("Ollama")
  )
  #expect(
    ModelCapabilityResolver.webSearchMenuSubtitle(
      kind: .openai,
      modelID: "gpt-6.3-astra"
    ) == "Provider search fees apply"
  )
  #expect(
    ModelCapabilityResolver.webSearchMenuSubtitle(
      kind: .gemini,
      modelID: "gemini-2.0-flash",
      hasActiveClientTools: true
    ) == "Unavailable with MCP tools"
  )
  #expect(
    ModelCapabilityResolver.webSearchMenuSubtitle(
      kind: .deepSeek,
      modelID: "deepseek-flash"
    ) == "Billed as token usage"
  )
  #expect(
    ModelCapabilityResolver.webSearchMenuSubtitle(
      kind: .ollama,
      modelID: "llama3.3"
    ) == "Not supported by Ollama"
  )
}

@Test func openAIResponsesSerializesWebSearchStreamsActivityAndStripsReplay() async throws {
  let sse = Data(
    """
    event: response.output_item.added
    data: {"type":"response.output_item.added","item":{"id":"ws_1","type":"web_search_call","status":"in_progress"}}

    event: response.web_search_call.searching
    data: {"type":"response.web_search_call.searching","item_id":"ws_1"}

    event: response.output_item.done
    data: {"type":"response.output_item.done","item":{"id":"ws_1","type":"web_search_call","status":"completed","action":{"type":"search","query":"swift 6.2 release","sources":[{"type":"url","url":"https://swift.org/blog/swift-6.2/"},{"type":"url","url":"https://swift.org/blog/swift-6.2/#section"}]}}}

    event: response.output_text.delta
    data: {"type":"response.output_text.delta","delta":"Swift 6.2 is out."}

    event: response.completed
    data: {"type":"response.completed","response":{"id":"resp_ws","model":"gpt-6.3-astra","status":"completed","output":[{"id":"ws_1","type":"web_search_call","status":"completed","action":{"type":"search","query":"swift 6.2 release","sources":[{"type":"url","url":"https://swift.org/blog/swift-6.2/"},{"type":"url","url":"https://github.com/swiftlang/swift"}]}},{"id":"msg_1","type":"message","role":"assistant","content":[{"type":"output_text","text":"Swift 6.2 is out.","annotations":[{"type":"url_citation","url":"https://swift.org","title":"Swift.org","start_index":0,"end_index":9}]}]}],"usage":{"input_tokens":100,"output_tokens":20}}}

    """.utf8
  )
  let transport = WebSearchMockTransport(streamChunks: [sse])
  let adapter = OpenAIResponsesAdapter(definition: BuiltInProviders.openAI, transport: transport)
  let stream = adapter.stream(
    request: ProviderRequest(
      model: "gpt-6.3-astra",
      messages: [.init(role: .user, content: "Latest Swift?")],
      options: .init(webSearch: .init(enabled: true)),
      tools: [sampleFunctionTool()]
    ),
    account: webSearchAccount(kind: .openai, providerID: BuiltInProviders.openAIID)
  )

  var activities: [ChatWebSearchActivity] = []
  var completed: ProviderResponse?
  for try await event in stream {
    switch event {
    case .webSearchActivity(let activity):
      activities.append(activity)
    case .completed(let response):
      completed = response
    default:
      break
    }
  }

  let httpRequest = try #require(await transport.lastRequest())
  let body = try #require(
    JSONDecoder.provider.decode(JSONValue.self, from: try #require(httpRequest.httpBody)).objectValue
  )
  let tools = try #require(body["tools"]?.arrayValue)
  #expect(tools.count == 2)
  #expect(tools.contains(.object(["type": .string("web_search")])))
  let include = try #require(body["include"]?.arrayValue)
  #expect(include.contains(.string("web_search_call.action.sources")))

  #expect(activities.contains(where: { $0.id == "ws_1" && $0.status == .searching }))
  #expect(activities.contains(where: {
    $0.id == "ws_1"
      && $0.query == "swift 6.2 release"
      && $0.status == .completed
      && $0.results?.map(\.url) == ["https://swift.org/blog/swift-6.2/"]
  }))

  let response = try #require(completed)
  #expect(response.webSearches.count == 1)
  #expect(response.webSearches.first?.query == "swift 6.2 release")
  #expect(response.webSearches.first?.resultCount == 2)
  #expect(
    response.webSearches.first?.results?.map(\.url)
      == ["https://swift.org/blog/swift-6.2/", "https://github.com/swiftlang/swift"]
  )
  #expect(response.usage?.webSearchCount == 1)
  #expect(response.usage?.hasUnpricedCharges == true)
  #expect(response.citations.count == 1)

  if case .array(let replayItems)? = response.toolContinuation?.payload {
    #expect(!replayItems.contains(where: {
      if case .object(let dict) = $0, case .string("web_search_call")? = dict["type"] { return true }
      return false
    }))
  }
}

@Test func anthropicWebSearchStreamsServerToolWithoutTriggeringClientTools() async throws {
  let sse = Data(
    """
    event: message_start
    data: {"type":"message_start","message":{"id":"msg_1","model":"claude-sonnet-5-5","usage":{"input_tokens":50,"output_tokens":1}}}

    event: content_block_start
    data: {"type":"content_block_start","index":0,"content_block":{"type":"server_tool_use","id":"srv_1","name":"web_search","input":{}}}

    event: content_block_delta
    data: {"type":"content_block_delta","index":0,"delta":{"type":"input_json_delta","partial_json":"{\\"query\\":\\"claude news\\"}"}}

    event: content_block_stop
    data: {"type":"content_block_stop","index":0}

    event: content_block_start
    data: {"type":"content_block_start","index":1,"content_block":{"type":"web_search_tool_result","tool_use_id":"srv_1","content":[{"type":"web_search_result","url":"https://anthropic.com","title":"Anthropic"},{"type":"web_search_result","url":"https://anthropic.com/","title":"Anthropic"}]}}

    event: content_block_stop
    data: {"type":"content_block_stop","index":1}

    event: content_block_start
    data: {"type":"content_block_start","index":2,"content_block":{"type":"text","text":""}}

    event: content_block_delta
    data: {"type":"content_block_delta","index":2,"delta":{"type":"text_delta","text":"Latest news."}}

    event: content_block_stop
    data: {"type":"content_block_stop","index":2}

    event: message_delta
    data: {"type":"message_delta","delta":{"stop_reason":"end_turn"},"usage":{"output_tokens":15,"server_tool_use":{"web_search_requests":1}}}

    event: message_stop
    data: {"type":"message_stop"}

    """.utf8
  )
  let transport = WebSearchMockTransport(streamChunks: [sse])
  let adapter = AnthropicMessagesAdapter(definition: BuiltInProviders.anthropic, transport: transport)
  let stream = adapter.stream(
    request: ProviderRequest(
      model: "claude-sonnet-5-5",
      messages: [.init(role: .user, content: "Latest Claude news?")],
      options: .init(webSearch: .init(enabled: true, maxUses: 3)),
      tools: [sampleFunctionTool()]
    ),
    account: webSearchAccount(kind: .anthropic, providerID: BuiltInProviders.anthropicID)
  )

  var activities: [ChatWebSearchActivity] = []
  var completed: ProviderResponse?
  for try await event in stream {
    switch event {
    case .webSearchActivity(let activity):
      activities.append(activity)
    case .completed(let response):
      completed = response
    default:
      break
    }
  }

  let httpRequest = try #require(await transport.lastRequest())
  let body = try #require(
    JSONDecoder.provider.decode(JSONValue.self, from: try #require(httpRequest.httpBody)).objectValue
  )
  let tools = try #require(body["tools"]?.arrayValue)
  #expect(tools.count == 2)
  #expect(
    tools.contains(
      .object([
        "type": .string("web_search_20250305"),
        "name": .string("web_search"),
        "max_uses": .number(3),
      ])
    )
  )

  let response = try #require(completed)
  #expect(response.toolCalls.isEmpty)
  #expect(response.webSearches.count == 1)
  #expect(response.webSearches.first?.query == "claude news")
  #expect(response.webSearches.first?.resultCount == 1)
  #expect(
    response.webSearches.first?.results
      == [ChatWebSearchResult(url: "https://anthropic.com", title: "Anthropic")]
  )
  #expect(response.usage?.webSearchCount == 1)
  #expect(response.usage?.hasUnpricedCharges == true)
  #expect(activities.contains(where: { $0.id == "srv_1" && $0.status == .searching }))
  #expect(activities.contains(where: { $0.id == "srv_1" && $0.status == .completed && $0.resultCount == 1 }))
}

@Test func geminiGoogleSearchParsesQueriesAndGuardsLegacyModelsWithMCPTools() async throws {
  let responseData = Data(
    """
    {"candidates":[{"content":{"parts":[{"text":"Grounded answer."}]},"finishReason":"STOP","groundingMetadata":{"webSearchQueries":["swift concurrency","xcode 26"],"groundingChunks":[{"web":{"uri":"https://apple.com","title":"Apple"}}]}}],"usageMetadata":{"promptTokenCount":40,"candidatesTokenCount":12}}
    """.utf8
  )
  let transport = WebSearchMockTransport(data: responseData)
  let adapter = GeminiGenerateContentAdapter(definition: BuiltInProviders.gemini, transport: transport)

  let result = try await adapter.generate(
    request: ProviderRequest(
      model: "gemini-2.5-flash",
      messages: [.init(role: .user, content: "Check Apple news")],
      options: .init(webSearch: .init(enabled: true)),
      tools: [sampleFunctionTool()]
    ),
    account: webSearchAccount(kind: .gemini, providerID: BuiltInProviders.geminiID)
  )

  let httpRequest = try #require(await transport.lastRequest())
  let body = try #require(
    JSONDecoder.provider.decode(JSONValue.self, from: try #require(httpRequest.httpBody)).objectValue
  )
  let tools = try #require(body["tools"]?.arrayValue)
  #expect(tools.count == 2)
  #expect(tools.contains(.object(["google_search": .object([:])])))
  #expect(result.webSearches.count == 2)
  #expect(result.webSearches.map(\.query) == ["swift concurrency", "xcode 26"])
  #expect(result.webSearches.allSatisfy { $0.results == nil })
  #expect(result.usage?.webSearchCount == 2)
  #expect(result.usage?.hasUnpricedCharges == true)

  // Legacy Gemini 2.0 with active MCP function tools suppresses google_search.
  let legacyBody = adapter.requestBody(
    ProviderRequest(
      model: "gemini-2.0-flash",
      messages: [.init(role: .user, content: "Hello")],
      options: .init(webSearch: .init(enabled: true)),
      tools: [sampleFunctionTool()]
    )
  )
  let legacyTools = try #require(legacyBody["tools"]?.arrayValue)
  #expect(legacyTools.count == 1)
  #expect(!legacyTools.contains(.object(["google_search": .object([:])])))
}

@Test func xAIWebSearchRespectsReportedTicksBilling() async throws {
  let responseData = Data(
    """
    {"id":"resp_xai","model":"grok-4.7","status":"completed","output":[{"id":"ws_x1","type":"web_search_call","status":"completed","action":{"query":"xai news"}},{"id":"msg_1","type":"message","role":"assistant","content":[{"type":"output_text","text":"Grok answer"}]}],"usage":{"input_tokens":50,"output_tokens":10,"cost_in_usd_ticks":55000000}}
    """.utf8
  )
  let transport = WebSearchMockTransport(data: responseData)
  let adapter = XAIResponsesAdapter(definition: BuiltInProviders.xAI, transport: transport)
  let response = try await adapter.generate(
    request: ProviderRequest(
      model: "grok-4.7",
      messages: [.init(role: .user, content: "Latest xAI?")],
      options: .init(webSearch: .init(enabled: true))
    ),
    account: webSearchAccount(kind: .xAI, providerID: BuiltInProviders.xAIID)
  )

  let httpRequest = try #require(await transport.lastRequest())
  let body = try #require(
    JSONDecoder.provider.decode(JSONValue.self, from: try #require(httpRequest.httpBody)).objectValue
  )
  #expect(body["tools"] == .array([.object(["type": .string("web_search")])]))
  #expect(response.webSearches.count == 1)
  #expect(response.usage?.webSearchCount == 1)
  // Because xAI reported total cost_in_usd_ticks, hasUnpricedCharges stays nil/false.
  #expect(response.usage?.hasUnpricedCharges != true)
}

@Test func openRouterUsesServerToolAndKeepsReportedCostExact() async throws {
  let responseData = Data(
    """
    {"id":"gen_1","model":"openai/gpt-5.2","choices":[{"message":{"role":"assistant","content":"Found it.","annotations":[{"type":"url_citation","url_citation":{"url":"https://example.com","title":"Example"}}]},"finish_reason":"stop"}],"usage":{"prompt_tokens":30,"completion_tokens":10,"cost":0.012}}
    """.utf8
  )
  let transport = WebSearchMockTransport(data: responseData)
  let adapter = OpenAICompatibleAdapter(definition: BuiltInProviders.openRouter, transport: transport)
  let response = try await adapter.generate(
    request: ProviderRequest(
      model: "openai/gpt-5.2",
      messages: [.init(role: .user, content: "Check example.com")],
      options: .init(webSearch: .init(enabled: true))
    ),
    account: webSearchAccount(kind: .openRouter, providerID: BuiltInProviders.openRouterID)
  )

  let httpRequest = try #require(await transport.lastRequest())
  let body = try #require(
    JSONDecoder.provider.decode(JSONValue.self, from: try #require(httpRequest.httpBody)).objectValue
  )
  #expect(body["plugins"] == nil)
  #expect(body["model"] == .string("openai/gpt-5.2"))
  #expect(body["tools"] == .array([.object(["type": .string("openrouter:web_search")])]))
  #expect(response.webSearches.count == 1)
  #expect(response.usage?.webSearchCount == 1)
  #expect(response.usage?.hasUnpricedCharges != true)
}

@Test func deepSeekWebSearchNeverTriggersClientToolLoopAndStaysTokenBilled() async throws {
  let sse = Data(
    """
    data: {"id":"ds_1","model":"deepseek-flash","choices":[{"delta":{"tool_calls":[{"index":0,"id":"ds_ws_1","type":"deepseek_web_search","function":{"name":"deepseek_web_search","arguments":"{\\"query\\":\\"deepseek v4\\"}"}}]}}]}

    data: {"id":"ds_1","model":"deepseek-flash","choices":[{"delta":{"content":"DeepSeek answer.","annotations":[{"type":"url_citation","url":"https://deepseek.com","title":"DeepSeek"}]},"finish_reason":"stop"}],"usage":{"prompt_tokens":120,"completion_tokens":20}}

    data: [DONE]

    """.utf8
  )
  let transport = WebSearchMockTransport(streamChunks: [sse])
  let adapter = OpenAICompatibleAdapter(definition: BuiltInProviders.deepSeek, transport: transport)
  let stream = adapter.stream(
    request: ProviderRequest(
      model: "deepseek-flash",
      messages: [.init(role: .user, content: "DeepSeek V4?")],
      options: .init(webSearch: .init(enabled: true))
    ),
    account: webSearchAccount(kind: .deepSeek, providerID: BuiltInProviders.deepSeekID)
  )

  var activities: [ChatWebSearchActivity] = []
  var completed: ProviderResponse?
  for try await event in stream {
    switch event {
    case .webSearchActivity(let activity):
      activities.append(activity)
    case .completed(let response):
      completed = response
    default:
      break
    }
  }

  let httpRequest = try #require(await transport.lastRequest())
  let body = try #require(
    JSONDecoder.provider.decode(JSONValue.self, from: try #require(httpRequest.httpBody)).objectValue
  )
  #expect(
    body["tools"]
      == .array([
        .object([
          "type": .string("deepseek_web_search"),
          "name": .string("deepseek_web_search"),
        ])
      ])
  )

  let response = try #require(completed)
  #expect(response.toolCalls.isEmpty)
  #expect(activities.contains(where: { $0.id == "ds_ws_1" && $0.query == "deepseek v4" }))
  #expect(response.webSearches.count == 1)
  #expect(response.usage?.webSearchCount == 1)
  #expect(response.usage?.hasUnpricedCharges != true)
}

@Test func legacyPayloadDecodingAndBillingAggregateWebSearchCounts() throws {
  let legacyOptionsJSON = Data(#"{"temperature":0.7}"#.utf8)
  let decodedOptions = try JSONDecoder.provider.decode(ProviderRequestOptions.self, from: legacyOptionsJSON)
  #expect(decodedOptions.webSearch == nil)

  let usage = ProviderUsage(
    inputTokens: 1_000,
    outputTokens: 200,
    hasUnpricedCharges: true,
    webSearchCount: 2
  )
  let message = ChatMessage(
    role: .assistant,
    content: "Answer",
    webSearches: [
      .init(id: "s1", query: "q1", status: .completed),
      .init(id: "s2", query: "q2", status: .completed),
    ],
    status: .complete,
    usage: usage,
    metadata: [
      ChatBilling.costKey: "0.0005",
      ChatBilling.accuracyKey: ChatCostAccuracy.calculated.rawValue,
      ChatBilling.completenessKey: "false",
    ]
  )
  let snapshot = ChatBilling.snapshot(for: message)
  #expect(snapshot.webSearchCount == 2)
  #expect(snapshot.isComplete == false)

  let aggregate = ChatBilling.aggregate(messages: [message])
  #expect(aggregate.webSearchCount == 2)
  #expect(UsageAnalyticsFormatting.webSearchCountLabel(1) == "1 web search")
  #expect(UsageAnalyticsFormatting.webSearchCountLabel(2) == "2 web searches")
}

@Test func citationOffsetsNormalizeUnicodeScalarsAndUTF8BytesAcrossEmojis() throws {
  let markdown = """
  ### 📉 Outages

  ### 💼 AI Moves
  * Nvidia debt boom.

  ### 📱 Hardware
  * Shipments in June–July.

  ### 💡 Other
  * Buzz in Los Angeles.
  """

  // Verify Unicode scalar -> UTF-16 conversion (OpenAI / OpenRouter / xAI / DeepSeek).
  let boomRange = try #require(markdown.range(of: "boom"))
  let boomScalarEnd = markdown.unicodeScalars.distance(
    from: markdown.unicodeScalars.startIndex,
    to: boomRange.upperBound
  )
  let boomUTF16End = boomRange.upperBound.utf16Offset(in: markdown)
  #expect(boomUTF16End == boomScalarEnd + 2)
  #expect(
    ChatCitationOffsets.utf16Offset(fromUnicodeScalarOffset: boomScalarEnd, in: markdown)
      == boomUTF16End
  )

  // Verify UTF-8 byte -> UTF-16 conversion (Gemini groundingSupports).
  let julyRange = try #require(markdown.range(of: "June–July."))
  let julyUTF8End = markdown.utf8.distance(
    from: markdown.utf8.startIndex,
    to: julyRange.upperBound
  )
  let julyUTF16End = julyRange.upperBound.utf16Offset(in: markdown)
  #expect(julyUTF8End > julyUTF16End)
  #expect(
    ChatCitationOffsets.utf16Offset(fromUTF8Offset: julyUTF8End, in: markdown)
      == julyUTF16End
  )

  // Legacy saved chat with raw Unicode scalar endIndex self-heals instead of splitting "bo|om.".
  let legacyBoom = ChatCitation(
    url: "https://www.theinformation.com",
    endIndex: boomScalarEnd
  )
  let resolvedBoom = try #require(
    ChatCitationOffsets.resolvedInsertionIndex(for: legacyBoom, in: markdown)
  )
  #expect(markdown[..<resolvedBoom].hasSuffix("boom."))

  let laRange = try #require(markdown.range(of: "Los Angeles"))
  let laScalarEnd = markdown.unicodeScalars.distance(
    from: markdown.unicodeScalars.startIndex,
    to: laRange.upperBound
  )
  let legacyLA = ChatCitation(
    url: "https://example.com/la",
    endIndex: laScalarEnd
  )
  let resolvedLA = try #require(
    ChatCitationOffsets.resolvedInsertionIndex(for: legacyLA, in: markdown)
  )
  #expect(markdown[..<resolvedLA].hasSuffix("Los Angeles."))
}

@Test func openRouterAndGeminiAdaptersNormalizeCitationIndicesToUTF16() async throws {
  let content = "### 📉 News\n### 💼 AI\nDebt boom."
  let boomRange = try #require(content.range(of: "boom"))
  let scalarEnd = content.unicodeScalars.distance(
    from: content.unicodeScalars.startIndex,
    to: boomRange.upperBound
  )
  let expectedUTF16End = boomRange.upperBound.utf16Offset(in: content)

  let openRouterJSON = Data(
    """
    {"id":"gen_emoji","model":"deepseek-ai/deepseek-v4.1-flash","choices":[{"message":{"role":"assistant","content":"### 📉 News\\n### 💼 AI\\nDebt boom.","annotations":[{"type":"url_citation","url_citation":{"url":"https://www.theinformation.com","title":"The Information","end_index":\(scalarEnd)}}]},"finish_reason":"stop"}]}
    """.utf8
  )
  let openRouterAdapter = OpenAICompatibleAdapter(
    definition: BuiltInProviders.openRouter,
    transport: WebSearchMockTransport(data: openRouterJSON)
  )
  let openRouterResponse = try await openRouterAdapter.generate(
    request: ProviderRequest(
      model: "deepseek-ai/deepseek-v4.1-flash",
      messages: [.init(role: .user, content: "News?")],
      options: .init(webSearch: .init(enabled: true))
    ),
    account: webSearchAccount(kind: .openRouter, providerID: BuiltInProviders.openRouterID)
  )
  #expect(openRouterResponse.citations.first?.endIndex == expectedUTF16End)

  let utf8End = content.utf8.distance(from: content.utf8.startIndex, to: boomRange.upperBound)
  let geminiJSON = Data(
    """
    {"candidates":[{"content":{"parts":[{"text":"### 📉 News\\n### 💼 AI\\nDebt boom."}]},"finishReason":"STOP","groundingMetadata":{"webSearchQueries":["ai news"],"groundingChunks":[{"web":{"uri":"https://www.theinformation.com","title":"The Information"}}],"groundingSupports":[{"segment":{"endIndex":\(utf8End),"text":"Debt boom"},"groundingChunkIndices":[0]}]}}]}
    """.utf8
  )
  let geminiAdapter = GeminiGenerateContentAdapter(
    definition: BuiltInProviders.gemini,
    transport: WebSearchMockTransport(data: geminiJSON)
  )
  let geminiResponse = try await geminiAdapter.generate(
    request: ProviderRequest(
      model: "gemini-2.5-flash",
      messages: [.init(role: .user, content: "News?")],
      options: .init(webSearch: .init(enabled: true))
    ),
    account: webSearchAccount(kind: .gemini, providerID: BuiltInProviders.geminiID)
  )
  #expect(geminiResponse.citations.first?.endIndex == expectedUTF16End)
  #expect(
    geminiResponse.webSearches.first?.results
      == [ChatWebSearchResult(url: "https://www.theinformation.com", title: "The Information")]
  )
}

@Test func webSearchActivityDecodesLegacyPayloadsAndMergesDeduplicatedResults() throws {
  let legacyJSON = Data(#"{"id":"ws_legacy","query":"swift","status":"completed","resultCount":3}"#.utf8)
  let decoded = try JSONDecoder.provider.decode(ChatWebSearchActivity.self, from: legacyJSON)
  #expect(decoded.id == "ws_legacy")
  #expect(decoded.resultCount == 3)
  #expect(decoded.results == nil)

  let initial = ChatWebSearchActivity(id: "ws_1", query: "terminal tabs", status: .searching)
  let update = ChatWebSearchActivity(
    id: "ws_1",
    query: nil,
    status: .completed,
    results: [
      ChatWebSearchResult(url: "https://itldc.com/post", title: nil),
      ChatWebSearchResult(url: "https://itldc.com/post#top", title: "Best Mac Terminal Apps"),
      ChatWebSearchResult(url: "https://docs.warp.dev/tabs", title: "Vertical Tabs"),
    ]
  )
  let merged = initial.merging(update)
  #expect(merged.query == "terminal tabs")
  #expect(merged.status == .completed)
  #expect(merged.resultCount == 2)
  #expect(
    merged.results == [
      ChatWebSearchResult(url: "https://itldc.com/post", title: "Best Mac Terminal Apps"),
      ChatWebSearchResult(url: "https://docs.warp.dev/tabs", title: "Vertical Tabs"),
    ]
  )
}

private extension JSONValue {
  var arrayValue: [JSONValue]? {
    guard case .array(let value) = self else { return nil }
    return value
  }
}
