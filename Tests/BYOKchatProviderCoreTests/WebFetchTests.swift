import Foundation
import Testing

@testable import BYOKchatProviderCore

private actor MockWebFetchTransport: WebFetchHTTPTransport {
  private let handler: @Sendable (URL) async throws -> WebFetchResponse
  private var requestedURLs: [URL] = []

  init(handler: @escaping @Sendable (URL) async throws -> WebFetchResponse) {
    self.handler = handler
  }

  func fetch(
    url: URL,
    timeout: TimeInterval,
    maxBytes: Int,
    maxRedirects: Int
  ) async throws -> WebFetchResponse {
    requestedURLs.append(url)
    return try await handler(url)
  }

  func urls() -> [URL] { requestedURLs }
}

private actor ScriptedStreamingRuntime: ProviderStreamingRuntime {
  private var responses: [ProviderResponse]
  private var recordedRequests: [ProviderRequest] = []

  init(responses: [ProviderResponse]) {
    self.responses = responses
  }

  func stream(
    request: ProviderRequest,
    accountID: ProviderAccountID
  ) async throws -> AsyncThrowingStream<ProviderStreamEvent, Error> {
    recordedRequests.append(request)
    let next = responses.isEmpty ? nil : responses.removeFirst()
    return AsyncThrowingStream { continuation in
      if let next {
        if !next.text.isEmpty {
          continuation.yield(.textDelta(next.text))
        }
        continuation.yield(.completed(next))
      }
      continuation.finish()
    }
  }

  func requests() -> [ProviderRequest] { recordedRequests }
}

@Test func webFetchURLValidatorBlocksPrivateLocalAndObfuscatedHosts() throws {
  let valid = [
    "https://docs.swift.org/swift-book/",
    "http://example.com/articles/1?ref=test",
    "https://8.8.8.8/dns",
  ]
  for raw in valid {
    _ = try WebFetchURLValidator.validate(raw)
  }

  let blocked = [
    "",
    "file:///etc/passwd",
    "ftp://example.com/file.txt",
    "javascript:alert(1)",
    "https://user:pass@example.com/",
    "http://localhost:11434/api/tags",
    "http://localhost./",
    "http://sub.localhost/",
    "http://my-mac.local/",
    "http://ollama/v1/models",
    "http://service.internal/secret",
    "http://127.0.0.1:11434",
    "http://0.0.0.0/",
    "http://10.0.0.5/",
    "http://172.16.0.1/",
    "http://192.168.1.1/",
    "http://169.254.169.254/latest/meta-data/",
    "http://100.64.0.1/",
    "http://224.0.0.1/",
    "http://[::1]:8080/",
    "http://[::]/",
    "http://[fc00::1]/",
    "http://[fe80::1]/",
    "http://[ff02::1]/",
    "http://[::ffff:127.0.0.1]/",
    "http://[::ffff:169.254.169.254]/",
    "http://[::ffff:7f00:1]/",
    "http://2130706433/",
    "http://0177.0.0.1/",
    "http://0x7f.0.0.1/",
  ]
  for raw in blocked {
    #expect(throws: Error.self) {
      _ = try WebFetchURLValidator.validate(raw)
    }
  }
}

@Test func htmlTextExtractorStripsNoisePreservesStructureAndTruncatesCleanly() {
  let html = """
  <!doctype html>
  <html>
  <head>
    <title>Swift 6 &amp; Concurrency &mdash; Guide</title>
    <style>body { color: red; }</style>
    <script>console.log("ignore me");</script>
  </head>
  <body>
    <nav>Home | Pricing | Login</nav>
    <article>
      <h1>Structured Concurrency</h1>
      <p>Actors isolate mutable state safely&#39;s guarantee &#x1F680;.</p>
      <ul>
        <li>Sendable checks</li>
        <li>Actor isolation</li>
      </ul>
      <p>This paragraph ensures the article body is long enough to be selected over the full page wrapper, containing detailed technical guidance on Swift 6 strict concurrency checking across iOS and macOS targets.</p>
    </article>
    <footer>Copyright 2026</footer>
  </body>
  </html>
  """

  let extracted = HTMLTextExtractor.extract(from: html, maxChars: 2_000)
  #expect(extracted.title == "Swift 6 & Concurrency — Guide")
  #expect(extracted.truncated == false)
  #expect(extracted.content.contains("# Structured Concurrency"))
  #expect(extracted.content.contains("- Sendable checks"))
  #expect(extracted.content.contains("safely's guarantee 🚀"))
  #expect(!extracted.content.contains("ignore me"))
  #expect(!extracted.content.contains("Home | Pricing"))
  #expect(!extracted.content.contains("Copyright 2026"))

  let truncated = HTMLTextExtractor.extract(from: html, maxChars: 90)
  #expect(truncated.truncated == true)
  #expect(truncated.content.count <= 90)
}

@Test func builtInWebFetchToolHandlesHTMLJSONPDFBinaryAndBlockedURLs() async throws {
  let transport = MockWebFetchTransport { url in
    switch url.path {
    case "/article":
      return WebFetchResponse(
        finalURL: try #require(URL(string: "https://docs.example.com/article-final")),
        statusCode: 200,
        contentType: "text/html; charset=utf-8",
        body: Data("<html><head><title>API Docs</title></head><body><p>Hello docs.</p></body></html>".utf8)
      )
    case "/data.json":
      return WebFetchResponse(
        finalURL: url,
        statusCode: 200,
        contentType: "application/json",
        body: Data(#"{"status":"ok","version":2}"#.utf8)
      )
    case "/paper.pdf":
      return WebFetchResponse(
        finalURL: url,
        statusCode: 200,
        contentType: "application/pdf",
        body: Data("%PDF-1.7".utf8)
      )
    case "/image.png":
      return WebFetchResponse(
        finalURL: url,
        statusCode: 200,
        contentType: "image/png",
        body: Data([0x89, 0x50, 0x4E, 0x47])
      )
    default:
      return WebFetchResponse(
        finalURL: url,
        statusCode: 404,
        contentType: "text/plain",
        body: Data("Not Found".utf8)
      )
    }
  }
  let tool = BuiltInWebFetchTool(transport: transport)

  let htmlResult = await tool.execute(
    ChatToolCall(
      id: "call_1",
      name: "fetch_url",
      arguments: .object(["url": .string("https://docs.example.com/article")])
    )
  )
  #expect(htmlResult.isError == false)
  let htmlPayload = try #require(htmlResult.content.objectValue)
  #expect(htmlPayload["title"] == .string("API Docs"))
  #expect(htmlPayload["final_url"] == .string("https://docs.example.com/article-final"))
  #expect(htmlPayload["note"] == .string(BuiltInWebFetchTool.untrustedContentNote))
  let citation = try #require(BuiltInWebFetchTool.citation(from: htmlResult))
  #expect(citation.url == "https://docs.example.com/article-final")
  #expect(citation.title == "API Docs")

  let jsonResult = await tool.execute(
    ChatToolCall(
      id: "call_2",
      name: "fetch_url",
      arguments: .object(["url": .string("https://docs.example.com/data.json")])
    )
  )
  #expect(jsonResult.isError == false)
  #expect(jsonResult.content.objectValue?["content_type"] == .string("application/json"))

  let pdfResult = await tool.execute(
    ChatToolCall(
      id: "call_3",
      name: "fetch_url",
      arguments: .object(["url": .string("https://docs.example.com/paper.pdf")])
    )
  )
  #expect(pdfResult.isError == true)
  #expect(BuiltInWebFetchTool.citation(from: pdfResult) == nil)

  let pngResult = await tool.execute(
    ChatToolCall(
      id: "call_4",
      name: "fetch_url",
      arguments: .object(["url": .string("https://docs.example.com/image.png")])
    )
  )
  #expect(pngResult.isError == true)

  let notFoundResult = await tool.execute(
    ChatToolCall(
      id: "call_5",
      name: "fetch_url",
      arguments: .object(["url": .string("https://docs.example.com/missing")])
    )
  )
  #expect(notFoundResult.isError == true)

  // Blocked SSRF host must fail before touching the HTTP transport.
  let countBeforeBlocked = await transport.urls().count
  let blockedResult = await tool.execute(
    ChatToolCall(
      id: "call_6",
      name: "fetch_url",
      arguments: .object(["url": .string("http://127.0.0.1:11434/api/tags")])
    )
  )
  #expect(blockedResult.isError == true)
  #expect(await transport.urls().count == countBeforeBlocked)
}

@Test func builtInToolOptionsDefaultOnDecodeLegacyAndGatePerConversation() async throws {
  let legacyOptions = try JSONDecoder.provider.decode(
    ProviderRequestOptions.self,
    from: Data(#"{"temperature":0.4}"#.utf8)
  )
  #expect(legacyOptions.builtInTools == nil)
  #expect(legacyOptions.isBuiltInToolEnabled(.fetchURL) == true)

  var modified = legacyOptions
  modified.setBuiltInTool(.fetchURL, enabled: false)
  #expect(modified.builtInTools == ["fetch_url": false])
  #expect(modified.isBuiltInToolEnabled(.fetchURL) == false)

  modified.setBuiltInTool(.fetchURL, enabled: true)
  #expect(modified.builtInTools == nil)
  #expect(modified.isBuiltInToolEnabled(.fetchURL) == true)

  let store = ConversationStore(
    persistence: InMemoryConversationWorkspacePersistence(),
    blobs: InMemoryAttachmentBlobStore(),
    searchIndex: nil
  )
  try await store.load()

  let defaultChat = try await store.createConversation(
    providerID: BuiltInProviders.openAIID,
    accountID: "acct-1",
    modelID: "gpt-6.3-astra"
  )
  var disabledOptions = ProviderRequestOptions()
  disabledOptions.setBuiltInTool(.fetchURL, enabled: false)
  let disabledChat = try await store.createConversation(
    providerID: BuiltInProviders.openAIID,
    accountID: "acct-1",
    modelID: "gpt-6.3-astra",
    options: disabledOptions
  )
  let starterChat = try await store.createConversation(
    providerID: StarterPreviewTarget.providerID,
    accountID: StarterPreviewTarget.accountID,
    modelID: StarterPreviewTarget.modelID
  )

  let runtime = BuiltInToolRuntime(conversations: store, runJSEnabled: false)
  let defaultTools = await runtime.availableTools(conversationID: defaultChat.id)
  #expect(defaultTools.map(\.name) == ["fetch_url"])

  // Legacy per-chat builtInTools overrides no longer suppress global Web Fetch.
  let legacyDisabledTools = await runtime.availableTools(conversationID: disabledChat.id)
  #expect(legacyDisabledTools.map(\.name) == ["fetch_url"])

  let starterTools = await runtime.availableTools(conversationID: starterChat.id)
  #expect(starterTools.isEmpty)

  await runtime.setWebFetchEnabled(false)
  let globallyDisabledTools = await runtime.availableTools(conversationID: defaultChat.id)
  #expect(globallyDisabledTools.isEmpty)

  let rejectedCall = await runtime.execute(
    ChatToolCall(
      id: "call_disabled",
      name: "fetch_url",
      arguments: .object(["url": .string("https://example.com")])
    ),
    conversationID: defaultChat.id
  )
  #expect(rejectedCall.isError == true)

  await runtime.setWebFetchEnabled(true)
  let reenabledTools = await runtime.availableTools(conversationID: defaultChat.id)
  #expect(reenabledTools.map(\.name) == ["fetch_url"])
  #expect(BuiltInToolDescriptor.displayName(forToolName: "fetch_url") == "Web Fetch")
}

@Test func chatRuntimeMergesFetchCitationsEnforcesTurnCapAndGuardsGemini20() async throws {
  let providerWorkspace = ProviderWorkspaceStore(
    persistence: InMemoryProviderWorkspacePersistence()
  )
  try await providerWorkspace.load()
  let openAIAccount = ProviderAccount(
    kind: .openai,
    providerID: BuiltInProviders.openAIID,
    label: "OpenAI"
  )
  let geminiAccount = ProviderAccount(
    kind: .gemini,
    providerID: BuiltInProviders.geminiID,
    label: "Gemini"
  )
  try await providerWorkspace.upsertAccount(openAIAccount)
  try await providerWorkspace.upsertAccount(geminiAccount)

  let store = ConversationStore(
    persistence: InMemoryConversationWorkspacePersistence(),
    blobs: InMemoryAttachmentBlobStore(),
    searchIndex: nil
  )
  try await store.load()

  let fetchTransport = MockWebFetchTransport { url in
    WebFetchResponse(
      finalURL: url,
      statusCode: 200,
      contentType: "text/html",
      body: Data("<html><head><title>Page \(url.path)</title></head><body><p>Body for \(url.path).</p></body></html>".utf8)
    )
  }
  let builtInRuntime = BuiltInToolRuntime(
    conversations: store,
    webFetchTool: BuiltInWebFetchTool(transport: fetchTransport)
  )

  // Round 1 requests maxCallsPerTurn + 1 fetch_url calls -> first maxCallsPerTurn succeed, last hits per-turn cap.
  let limit = BuiltInWebFetchTool.maxCallsPerTurn
  let calls = (1...(limit + 1)).map { index in
    ChatToolCall(
      id: "fetch_\(index)",
      name: "fetch_url",
      arguments: .object(["url": .string("https://example.com/page-\(index)")])
    )
  }
  let streaming = ScriptedStreamingRuntime(
    responses: [
      ProviderResponse(
        text: "",
        providerID: BuiltInProviders.openAIID,
        accountID: openAIAccount.id,
        modelID: "gpt-6.3-astra",
        finishReason: "tool_calls",
        toolCalls: calls
      ),
      ProviderResponse(
        text: "Summarized all fetched pages.",
        providerID: BuiltInProviders.openAIID,
        accountID: openAIAccount.id,
        modelID: "gpt-6.3-astra",
        finishReason: "stop",
        citations: [ChatCitation(url: "https://example.com/page-1", title: "Native Citation")]
      ),
    ]
  )
  let chatRuntime = ChatRuntime(
    providerRuntime: streaming,
    providerWorkspace: providerWorkspace,
    conversations: store,
    toolRuntime: builtInRuntime
  )

  let openAIChat = try await store.createConversation(
    providerID: BuiltInProviders.openAIID,
    accountID: openAIAccount.id,
    modelID: "gpt-6.3-astra"
  )
  var completedMessage: ChatMessage?
  for try await event in await chatRuntime.send(
    conversationID: openAIChat.id,
    userText: "Read these pages"
  ) {
    if case .completed(let message) = event {
      completedMessage = message
    }
  }

  let finished = try #require(completedMessage)
  #expect(await fetchTransport.urls().count == limit)
  let roundResults = try #require(finished.toolRounds?.first?.results)
  #expect(roundResults.count == limit + 1)
  #expect(roundResults.prefix(limit).allSatisfy { !$0.isError })
  #expect(roundResults.last?.isError == true)
  // Native citation for page-1 is preserved without duplicating; remaining fetched pages are merged.
  #expect(finished.citations?.count == limit)
  #expect(finished.citations?.first?.title == "Native Citation")

  // Gemini 2.0 with Web Search enabled suppresses default-on fetch_url so Web Search works.
  let geminiStreaming = ScriptedStreamingRuntime(
    responses: [
      ProviderResponse(
        text: "Grounded answer.",
        providerID: BuiltInProviders.geminiID,
        accountID: geminiAccount.id,
        modelID: "gemini-2.0-flash",
        finishReason: "STOP"
      )
    ]
  )
  let geminiRuntime = ChatRuntime(
    providerRuntime: geminiStreaming,
    providerWorkspace: providerWorkspace,
    conversations: store,
    toolRuntime: builtInRuntime
  )
  let geminiChat = try await store.createConversation(
    providerID: BuiltInProviders.geminiID,
    accountID: geminiAccount.id,
    modelID: "gemini-2.0-flash",
    options: ProviderRequestOptions(webSearch: WebSearchOptions(enabled: true))
  )
  for try await _ in await geminiRuntime.send(
    conversationID: geminiChat.id,
    userText: "Latest news?"
  ) {}

  let geminiRequest = try #require(await geminiStreaming.requests().first)
  #expect(geminiRequest.tools.isEmpty)
  #expect(geminiRequest.options.webSearch?.enabled == true)
}

@Test func chatRuntimeGlobalWebSearchProviderOverridesPerChatOptionsAndExcludesStarterPreview() async throws {
  let providerWorkspace = ProviderWorkspaceStore(
    persistence: InMemoryProviderWorkspacePersistence()
  )
  try await providerWorkspace.load()
  let openAIAccount = ProviderAccount(
    kind: .openai,
    providerID: BuiltInProviders.openAIID,
    label: "OpenAI"
  )
  try await providerWorkspace.upsertAccount(openAIAccount)

  let store = ConversationStore(
    persistence: InMemoryConversationWorkspacePersistence(),
    blobs: InMemoryAttachmentBlobStore(),
    searchIndex: nil
  )
  try await store.load()

  let streaming = ScriptedStreamingRuntime(
    responses: [
      ProviderResponse(
        text: "Answer 1",
        providerID: BuiltInProviders.openAIID,
        accountID: openAIAccount.id,
        modelID: "gpt-6.3-astra",
        finishReason: "stop"
      ),
      ProviderResponse(
        text: "Answer 2",
        providerID: BuiltInProviders.openAIID,
        accountID: openAIAccount.id,
        modelID: "gpt-6.3-astra",
        finishReason: "stop"
      ),
      ProviderResponse(
        text: "Starter answer",
        providerID: StarterPreviewTarget.providerID,
        accountID: StarterPreviewTarget.accountID,
        modelID: StarterPreviewTarget.modelID,
        finishReason: "stop"
      ),
    ]
  )
  let runtime = ChatRuntime(
    providerRuntime: streaming,
    providerWorkspace: providerWorkspace,
    conversations: store,
    isWebSearchEnabled: { true }
  )

  let chatWithoutOption = try await store.createConversation(
    providerID: BuiltInProviders.openAIID,
    accountID: openAIAccount.id,
    modelID: "gpt-6.3-astra"
  )
  for try await _ in await runtime.send(conversationID: chatWithoutOption.id, userText: "Hi") {}

  await runtime.setWebSearchEnabled(false)
  let chatWithLegacyOption = try await store.createConversation(
    providerID: BuiltInProviders.openAIID,
    accountID: openAIAccount.id,
    modelID: "gpt-6.3-astra",
    options: ProviderRequestOptions(webSearch: WebSearchOptions(enabled: true))
  )
  for try await _ in await runtime.send(conversationID: chatWithLegacyOption.id, userText: "Hi again") {}

  await runtime.setWebSearchEnabled(true)
  let starterChat = try await store.createConversation(
    providerID: StarterPreviewTarget.providerID,
    accountID: StarterPreviewTarget.accountID,
    modelID: StarterPreviewTarget.modelID
  )
  for try await _ in await runtime.send(conversationID: starterChat.id, userText: "Starter hi") {}

  let requests = await streaming.requests()
  #expect(requests.count == 3)
  #expect(requests[0].options.webSearch?.enabled == true)
  #expect(requests[1].options.webSearch == nil)
  #expect(requests[2].options.webSearch == nil)
}
