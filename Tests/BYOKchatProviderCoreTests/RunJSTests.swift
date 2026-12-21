import Foundation
import Testing

@testable import BYOKchatProviderCore

private actor RunJSScriptedStreamingRuntime: ProviderStreamingRuntime {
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

@Test func runJSMetadataFeatureFlagAndHiddenToolsVisibility() {
  #expect(BYOKFeatureFlags.builtInRunJS == true)
  #expect(BuiltInToolDescriptor.displayName(forToolName: "run_js") == "JavaScript")
  #expect(BuiltInToolDescriptor.runJS.isUserConfigurable == false)
  #expect(BuiltInToolDescriptor.fetchURL.isUserConfigurable == false)
  #expect(!BuiltInToolDescriptor.userConfigurable.contains(where: { $0.id == .runJS }))
  #expect(!BuiltInToolDescriptor.userConfigurable.contains(where: { $0.id == .fetchURL }))
}

@Test func javaScriptLoopGuardInstrumentsLoopsWithoutMutatingStringsOrComments() {
  let sample = """
    // while (true) {}
    const label = "for (;;) {}";
    const obj = { for: 1, while: 2 };
    const x = obj.for + obj.while;
    while (x < 10) { break; }
    for (let i = 0; i < 3; i++) { break; }
    for (;;) ;
    """
  let instrumented = JavaScriptLoopGuard.instrument(sample)
  #expect(instrumented.contains("// while (true) {}"))
  #expect(instrumented.contains(#""for (;;) {}""#))
  #expect(instrumented.contains("obj.for + obj.while"))
  #expect(instrumented.contains("while (__byokGuard() && (x < 10))"))
  #expect(instrumented.contains("for (let i = 0; i < 3; i++) { __byokGuard(); "))
  #expect(instrumented.contains("for (; __byokGuard(); )"))
}

#if canImport(JavaScriptCore)
  @Test func builtInRunJSToolEvaluatesMathReturnLogsIsolationAndLoopGuards() async throws {
    let tool = BuiltInRunJSTool(timeoutSeconds: 1.0, maxLoopIterations: 10_000, maxOutputChars: 120)

    // Expression-style evaluation
    let mathResult = await tool.execute(
      ChatToolCall(
        id: "js_1",
        name: "run_js",
        arguments: .object(["code": .string("const vals = [10, 20, 30]; vals.reduce((a, b) => a + b, 0) / vals.length")])
      )
    )
    #expect(mathResult.isError == false)
    #expect(mathResult.content.objectValue?["result"] == .string("20"))
    #expect(mathResult.content.objectValue?["truncated"] == .bool(false))

    // Top-level return + console.log
    let returnResult = await tool.execute(
      ChatToolCall(
        id: "js_2",
        name: "run_js",
        arguments: .object([
          "code": .string("console.log('step', 1); const x = 6; return { product: x * 7 };")
        ])
      )
    )
    #expect(returnResult.isError == false)
    #expect(returnResult.content.objectValue?["result"] == .string(#"{"product":42}"#))
    if case .array(let logs)? = returnResult.content.objectValue?["logs"] {
      #expect(logs == [.string("step 1")])
    } else {
      Issue.record("Expected logs array in run_js result.")
    }

    // Fresh VM isolation: setting a global does not leak across calls.
    _ = await tool.execute(
      ChatToolCall(
        id: "js_3",
        name: "run_js",
        arguments: .object(["code": .string("var leakedSecret = 999; leakedSecret")])
      )
    )
    let isolatedResult = await tool.execute(
      ChatToolCall(
        id: "js_4",
        name: "run_js",
        arguments: .object(["code": .string("typeof leakedSecret")])
      )
    )
    #expect(isolatedResult.isError == false)
    #expect(isolatedResult.content.objectValue?["result"] == .string("undefined"))

    // Output truncation
    let longResult = await tool.execute(
      ChatToolCall(
        id: "js_5",
        name: "run_js",
        arguments: .object(["code": .string("'a'.repeat(500)")])
      )
    )
    #expect(longResult.isError == false)
    #expect(longResult.content.objectValue?["truncated"] == .bool(true))
    if case .string(let text)? = longResult.content.objectValue?["result"] {
      #expect(text.count == 120)
    } else {
      Issue.record("Expected truncated string result.")
    }

    // Infinite loops terminate cleanly via loop guard
    let whileLoop = await tool.execute(
      ChatToolCall(
        id: "js_6",
        name: "run_js",
        arguments: .object(["code": .string("while (true) {}")])
      )
    )
    #expect(whileLoop.isError == true)

    let forLoop = await tool.execute(
      ChatToolCall(
        id: "js_7",
        name: "run_js",
        arguments: .object(["code": .string("for (;;) ;")])
      )
    )
    #expect(forLoop.isError == true)

    // Empty / invalid input
    let emptyCode = await tool.execute(
      ChatToolCall(
        id: "js_8",
        name: "run_js",
        arguments: .object(["code": .string("   ")])
      )
    )
    #expect(emptyCode.isError == true)
  }

  @Test func builtInToolRuntimeAndChatRuntimeGateRunJSAndEnforceTurnCap() async throws {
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

    let chat = try await store.createConversation(
      providerID: BuiltInProviders.openAIID,
      accountID: openAIAccount.id,
      modelID: "gpt-6.3-astra"
    )
    let starterChat = try await store.createConversation(
      providerID: StarterPreviewTarget.providerID,
      accountID: StarterPreviewTarget.accountID,
      modelID: StarterPreviewTarget.modelID
    )

    // run_js remains active even when fetch_url is toggled off, and stays hidden on Starter Preview.
    let enabledRuntime = BuiltInToolRuntime(
      conversations: store,
      isWebFetchEnabled: { false },
      runJSEnabled: true
    )
    #expect(await enabledRuntime.availableTools(conversationID: chat.id).map(\.name) == ["run_js"])
    #expect(await enabledRuntime.availableTools(conversationID: starterChat.id).isEmpty)

    // Feature flag OFF hides and rejects run_js.
    let disabledRuntime = BuiltInToolRuntime(
      conversations: store,
      isWebFetchEnabled: { false },
      runJSEnabled: false
    )
    #expect(await disabledRuntime.availableTools(conversationID: chat.id).isEmpty)
    let rejected = await disabledRuntime.execute(
      ChatToolCall(id: "js_off", name: "run_js", arguments: .object(["code": .string("1 + 1")])),
      conversationID: chat.id
    )
    #expect(rejected.isError == true)

    // ChatRuntime enforces BuiltInRunJSTool.maxCallsPerTurn on run_js.
    let limit = BuiltInRunJSTool.maxCallsPerTurn
    let calls = (1...(limit + 1)).map { idx in
      ChatToolCall(
        id: "run_\(idx)",
        name: "run_js",
        arguments: .object(["code": .string("\(idx) * 10")])
      )
    }
    let streaming = RunJSScriptedStreamingRuntime(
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
          text: "Computed values.",
          providerID: BuiltInProviders.openAIID,
          accountID: openAIAccount.id,
          modelID: "gpt-6.3-astra",
          finishReason: "stop"
        ),
      ]
    )
    let chatRuntime = ChatRuntime(
      providerRuntime: streaming,
      providerWorkspace: providerWorkspace,
      conversations: store,
      toolRuntime: enabledRuntime
    )

    var completed: ChatMessage?
    for try await event in await chatRuntime.send(conversationID: chat.id, userText: "Compute") {
      if case .completed(let message) = event {
        completed = message
      }
    }
    let message = try #require(completed)
    let results = try #require(message.toolRounds?.first?.results)
    #expect(results.count == limit + 1)
    #expect(results.prefix(limit).allSatisfy { !$0.isError })
    #expect(results.last?.isError == true)
  }
#endif
