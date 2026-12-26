import Foundation
import Testing

@testable import BYOKchatProviderCore

#if canImport(FoundationNetworking)
  import FoundationNetworking
#endif

@Test func mcpHeaderMapperValidatesAndEncodesAnnotatedParameters() throws {
  let schema: JSONValue = .object([
    "type": .string("object"),
    "properties": .object([
      "region": .object([
        "type": .string("string"),
        "x-mcp-header": .string("Region"),
      ]),
      "attempt": .object([
        "type": .string("integer"),
        "x-mcp-header": .string("Attempt"),
      ]),
      "nested": .object([
        "type": .string("object"),
        "properties": .object([
          "enabled": .object([
            "type": .string("boolean"),
            "x-mcp-header": .string("Enabled"),
          ])
        ]),
      ]),
    ]),
  ])
  let bindings = try MCPToolHeaderMapper.bindings(from: schema)
  #expect(bindings.count == 3)
  let headers = try MCPToolHeaderMapper.headers(
    bindings: bindings,
    arguments: .object([
      "region": .string("Hello, 世界"),
      "attempt": .number(3),
      "nested": .object(["enabled": .bool(true)]),
    ])
  )
  #expect(headers["Mcp-Param-Region"] == "=?base64?SGVsbG8sIOS4lueVjA==?=")
  #expect(headers["Mcp-Param-Attempt"] == "3")
  #expect(headers["Mcp-Param-Enabled"] == "true")
}

@Test func mcpHeaderMapperRejectsNumberPropertiesAndInvalidTokens() {
  let numberSchema: JSONValue = .object([
    "type": .string("object"),
    "properties": .object([
      "ratio": .object([
        "type": .string("number"),
        "x-mcp-header": .string("Ratio"),
      ])
    ]),
  ])
  #expect(throws: MCPError.self) {
    _ = try MCPToolHeaderMapper.bindings(from: numberSchema)
  }

  let invalidHeaderSchema: JSONValue = .object([
    "type": .string("object"),
    "properties": .object([
      "value": .object([
        "type": .string("string"),
        "x-mcp-header": .string("Bad Header"),
      ])
    ]),
  ])
  #expect(throws: MCPError.self) {
    _ = try MCPToolHeaderMapper.bindings(from: invalidHeaderSchema)
  }
}

@Test func mcpHeaderMapperRejectsAnnotationsOutsideProperties() {
  let schema: JSONValue = .object([
    "type": .string("object"),
    "allOf": .array([
      .object([
        "type": .string("string"),
        "x-mcp-header": .string("Bad"),
      ])
    ]),
  ])
  #expect(throws: MCPError.self) {
    _ = try MCPToolHeaderMapper.bindings(from: schema)
  }
}

@Test func mcpToolNamesAreDeterministicAndServerScoped() {
  let first = MCPToolNamespace.exposedName(serverID: "server-a", remoteName: "search.web")
  let repeated = MCPToolNamespace.exposedName(serverID: "server-a", remoteName: "search.web")
  let other = MCPToolNamespace.exposedName(serverID: "server-b", remoteName: "search.web")
  let sameVisiblePrefix = MCPToolNamespace.exposedName(
    serverID: "server-a-but-different",
    remoteName: "search.web"
  )
  #expect(first == repeated)
  #expect(first != other)
  #expect(first != sameVisiblePrefix)
  #expect(first.count <= MCPToolNamespace.maximumExposedNameLength)
  #expect(first.allSatisfy { $0.isLetter || $0.isNumber || $0 == "_" || $0 == "-" })
}

@Test func modernMCPDiscoveryListsToolsAndCallsWithRequiredHeaders() async throws {
  let transport = ModernMCPTransport()
  let workspace = MCPWorkspaceStore(persistence: InMemoryMCPWorkspacePersistence())
  let vault = InMemoryMCPCredentialVault()
  let runtime = MCPRemoteRuntime(workspace: workspace, vault: vault, transport: transport)
  try await runtime.load()

  let server = MCPRemoteServer(
    id: "modern-server",
    name: "Modern",
    endpoint: URL(string: "https://mcp.example.com/mcp")!,
    authentication: MCPAuthentication(kind: .bearer)
  )
  try await runtime.saveServer(server, credential: "secret")

  let snapshot = try await runtime.refreshServer(server.id, force: true)
  #expect(snapshot.era == .modern)
  #expect(snapshot.protocolVersion == "2026-07-28")
  #expect(snapshot.serverInfo?.name == "Example MCP")
  #expect(snapshot.tools.count == 1)
  #expect(snapshot.tools.first?.headerBindings.count == 1)
  #expect(snapshot.expiresAt != nil)

  let output = try await runtime.callTool(
    serverID: server.id,
    remoteName: "get_weather",
    arguments: .object(["location": .string("Paris")])
  )
  #expect(output.isError == false)
  #expect(output.content == .string("21°C"))

  let requests = await transport.requests
  let discover = try #require(requests.first { requestMethod($0) == "server/discover" })
  #expect(discover.value(forHTTPHeaderField: "MCP-Protocol-Version") == "2026-07-28")
  #expect(discover.value(forHTTPHeaderField: "Mcp-Method") == "server/discover")
  #expect(discover.value(forHTTPHeaderField: "Authorization") == "Bearer secret")

  let call = try #require(requests.first { requestMethod($0) == "tools/call" })
  #expect(call.value(forHTTPHeaderField: "Mcp-Name") == "get_weather")
  #expect(call.value(forHTTPHeaderField: "Mcp-Param-Region") == "Paris")
  guard let body = call.httpBody,
    case .object(let root) = try JSONDecoder.provider.decode(JSONValue.self, from: body),
    case .object(let params)? = root["params"],
    case .object(let meta)? = params["_meta"]
  else {
    Issue.record("Missing modern MCP request metadata")
    return
  }
  #expect(meta["io.modelcontextprotocol/protocolVersion"] == .string("2026-07-28"))
}

@Test func modernMCPAcceptsRequestScopedSSEResponse() async throws {
  let transport = SSEMCPTransport()
  let workspace = MCPWorkspaceStore(persistence: InMemoryMCPWorkspacePersistence())
  let runtime = MCPRemoteRuntime(
    workspace: workspace,
    vault: InMemoryMCPCredentialVault(),
    transport: transport
  )
  try await runtime.load()
  let server = MCPRemoteServer(
    id: "sse-server",
    name: "SSE",
    endpoint: URL(string: "https://sse.example.com/mcp")!
  )
  try await runtime.saveServer(server, credential: nil)
  _ = try await runtime.refreshServer(server.id, force: true)

  let output = try await runtime.callTool(
    serverID: server.id,
    remoteName: "echo",
    arguments: .object(["value": .string("hello")])
  )
  #expect(output == MCPToolCallOutput(content: .string("hello"), isError: false))
}

@Test func mcpFallsBackToLegacyInitializeAndUsesSession() async throws {
  let transport = LegacyMCPTransport()
  let workspace = MCPWorkspaceStore(persistence: InMemoryMCPWorkspacePersistence())
  let runtime = MCPRemoteRuntime(
    workspace: workspace,
    vault: InMemoryMCPCredentialVault(),
    transport: transport
  )
  try await runtime.load()
  let server = MCPRemoteServer(
    id: "legacy-server",
    name: "Legacy",
    endpoint: URL(string: "https://legacy.example.com/mcp")!
  )
  try await runtime.saveServer(server, credential: nil)

  let snapshot = try await runtime.refreshServer(server.id, force: true)
  #expect(snapshot.era == .legacy)
  #expect(snapshot.protocolVersion == "2025-11-25")
  #expect(snapshot.tools.first?.remoteName == "legacy_search")

  let requests = await transport.requests
  #expect(requests.contains { requestMethod($0) == "server/discover" })
  #expect(requests.contains { requestMethod($0) == "initialize" })
  #expect(requests.contains { requestMethod($0) == "notifications/initialized" })
  let list = try #require(requests.first { requestMethod($0) == "tools/list" })
  #expect(list.value(forHTTPHeaderField: "Mcp-Session-Id") == "session-123")
  #expect(list.value(forHTTPHeaderField: "MCP-Protocol-Version") == "2025-11-25")
}

@Test func mcpWorkspaceNeverPersistsCredential() async throws {
  let persistence = InMemoryMCPWorkspacePersistence()
  let workspace = MCPWorkspaceStore(persistence: persistence)
  let vault = InMemoryMCPCredentialVault()
  let runtime = MCPRemoteRuntime(workspace: workspace, vault: vault)
  try await runtime.load()
  let server = MCPRemoteServer(
    id: "secret-server",
    name: "Secret",
    endpoint: URL(string: "https://example.com/mcp")!,
    authentication: MCPAuthentication(kind: .bearer)
  )
  try await runtime.saveServer(server, credential: "super-secret-token")
  let persisted = try await persistence.loadData()
  let data = try #require(persisted)
  let string = String(decoding: data, as: UTF8.self)
  let storedCredential = try await vault.credential(serverID: server.id)
  #expect(!string.contains("super-secret-token"))
  #expect(storedCredential == "super-secret-token")
}

@Test func mcpWorkspaceImportMergeAndReplaceAreDeterministic() async throws {
  let store = MCPWorkspaceStore(persistence: InMemoryMCPWorkspacePersistence())
  try await store.load()
  let first = MCPRemoteServer(
    id: "first",
    name: "First",
    endpoint: URL(string: "https://first.example.com/mcp")!
  )
  try await store.upsertServer(first)

  let second = MCPRemoteServer(
    id: "second",
    name: "Second",
    endpoint: URL(string: "https://second.example.com/mcp")!
  )
  let incoming = MCPWorkspaceState(servers: [first, second])
  let incomingData = try JSONEncoder.providerEncoder.encode(incoming)
  try await store.importConfiguration(incomingData, strategy: .keepExisting)
  let mergedIDs = Set(await store.allServers().map(\.id))
  #expect(mergedIDs == [first.id, second.id])

  let replacement = MCPWorkspaceState(servers: [second])
  try await store.importConfiguration(
    JSONEncoder.providerEncoder.encode(replacement),
    strategy: .replaceExisting
  )
  let replacedIDs = await store.allServers().map(\.id)
  #expect(replacedIDs == [second.id])
}

@Test func oldBackupWithoutMCPWorkspaceStillDecodes() throws {
  let json = """
    {
      "schemaVersion": 1,
      "exportedAt": 0,
      "providerWorkspace": {
        "schemaVersion": 2,
        "customProviders": [],
        "accounts": [],
        "modelRecords": [],
        "providerDefaultAccountIDs": {}
      },
      "conversationWorkspace": {
        "schemaVersion": 1,
        "conversations": []
      },
      "preferences": { "defaultSystemPrompt": "" }
    }
    """
  let backup = try JSONDecoder.provider.decode(BYOKchatBackup.self, from: Data(json.utf8))
  #expect(backup.mcpWorkspace == nil)
}

private actor ModernMCPTransport: ProviderHTTPTransport {
  private(set) var requests: [URLRequest] = []

  func data(for request: URLRequest) async throws -> ProviderHTTPResponse {
    requests.append(request)
    return response(for: request)
  }

  func stream(for request: URLRequest) async throws -> ProviderHTTPByteStream {
    requests.append(request)
    let response = response(for: request)
    return ProviderHTTPByteStream(
      statusCode: response.statusCode,
      headers: response.headers,
      chunks: AsyncThrowingStream { continuation in
        if !response.data.isEmpty { continuation.yield(response.data) }
        continuation.finish()
      }
    )
  }

  private func response(for request: URLRequest) -> ProviderHTTPResponse {
    switch requestMethod(request) {
    case "server/discover":
      return jsonResponse(
        """
        {"jsonrpc":"2.0","id":1,"result":{"resultType":"complete","supportedVersions":["2026-07-28"],"capabilities":{"tools":{}},"_meta":{"io.modelcontextprotocol/serverInfo":{"name":"Example MCP","version":"2.0"}},"ttlMs":60000,"cacheScope":"private"}}
        """
      )
    case "tools/list":
      return jsonResponse(
        """
        {"jsonrpc":"2.0","id":2,"result":{"resultType":"complete","tools":[{"name":"get_weather","description":"Get weather","inputSchema":{"type":"object","properties":{"location":{"type":"string","x-mcp-header":"Region"}},"required":["location"]}}],"ttlMs":60000,"cacheScope":"private"}}
        """
      )
    case "tools/call":
      return jsonResponse(
        """
        {"jsonrpc":"2.0","id":3,"result":{"resultType":"complete","content":[{"type":"text","text":"21°C"}],"isError":false}}
        """
      )
    default:
      return jsonResponse(
        """
        {"jsonrpc":"2.0","id":1,"error":{"code":-32601,"message":"Method not found"}}
        """,
        status: 404
      )
    }
  }
}

private actor SSEMCPTransport: ProviderHTTPTransport {
  func data(for request: URLRequest) async throws -> ProviderHTTPResponse {
    let stream = try await stream(for: request)
    var data = Data()
    for try await chunk in stream.chunks { data.append(chunk) }
    return ProviderHTTPResponse(statusCode: stream.statusCode, headers: stream.headers, data: data)
  }

  func stream(for request: URLRequest) async throws -> ProviderHTTPByteStream {
    switch requestMethod(request) {
    case "server/discover":
      return byteStream(
        json: """
        {"jsonrpc":"2.0","id":1,"result":{"resultType":"complete","supportedVersions":["2026-07-28"],"capabilities":{"tools":{}},"_meta":{"io.modelcontextprotocol/serverInfo":{"name":"SSE MCP","version":"1.0"}}}}
        """
      )
    case "tools/list":
      return byteStream(
        json: """
        {"jsonrpc":"2.0","id":2,"result":{"resultType":"complete","tools":[{"name":"echo","description":"Echo text","inputSchema":{"type":"object","properties":{"value":{"type":"string"}},"required":["value"]}}],"ttlMs":60000,"cacheScope":"private"}}
        """
      )
    case "tools/call":
      let sse = """
        event: message
        data: {"jsonrpc":"2.0","method":"notifications/progress","params":{"progress":0.5}}

        event: message
        data: {"jsonrpc":"2.0","id":3,"result":{"resultType":"complete","content":[{"type":"text","text":"hello"}],"isError":false}}

        """
      return ProviderHTTPByteStream(
        statusCode: 200,
        headers: ["Content-Type": "text/event-stream"],
        chunks: AsyncThrowingStream { continuation in
          let bytes = Data(sse.utf8)
          let midpoint = bytes.count / 2
          continuation.yield(Data(bytes.prefix(midpoint)))
          continuation.yield(Data(bytes.suffix(from: midpoint)))
          continuation.finish()
        }
      )
    default:
      return byteStream(
        json: """
        {"jsonrpc":"2.0","id":1,"error":{"code":-32601,"message":"Method not found"}}
        """,
        status: 404
      )
    }
  }
}

private actor LegacyMCPTransport: ProviderHTTPTransport {
  private(set) var requests: [URLRequest] = []

  func data(for request: URLRequest) async throws -> ProviderHTTPResponse {
    requests.append(request)
    return response(for: request)
  }

  func stream(for request: URLRequest) async throws -> ProviderHTTPByteStream {
    requests.append(request)
    let response = response(for: request)
    return ProviderHTTPByteStream(
      statusCode: response.statusCode,
      headers: response.headers,
      chunks: AsyncThrowingStream { continuation in
        if !response.data.isEmpty { continuation.yield(response.data) }
        continuation.finish()
      }
    )
  }

  private func response(for request: URLRequest) -> ProviderHTTPResponse {
    switch requestMethod(request) {
    case "server/discover":
      return ProviderHTTPResponse(
        statusCode: 400,
        headers: ["Content-Type": "text/plain"],
        data: Data("legacy".utf8)
      )
    case "initialize":
      return ProviderHTTPResponse(
        statusCode: 200,
        headers: [
          "Content-Type": "application/json",
          "Mcp-Session-Id": "session-123",
        ],
        data: Data(
          """
          {"jsonrpc":"2.0","id":2,"result":{"protocolVersion":"2025-11-25","capabilities":{"tools":{}},"serverInfo":{"name":"Legacy MCP","version":"1.0"}}}
          """.utf8
        )
      )
    case "notifications/initialized":
      return ProviderHTTPResponse(statusCode: 202, headers: [:], data: Data())
    case "tools/list":
      return jsonResponse(
        """
        {"jsonrpc":"2.0","id":3,"result":{"tools":[{"name":"legacy_search","description":"Search","inputSchema":{"type":"object"}}]}}
        """
      )
    default:
      return jsonResponse(
        """
        {"jsonrpc":"2.0","id":1,"error":{"code":-32601,"message":"Method not found"}}
        """,
        status: 404
      )
    }
  }
}

private func jsonResponse(_ json: String, status: Int = 200) -> ProviderHTTPResponse {
  ProviderHTTPResponse(
    statusCode: status,
    headers: ["Content-Type": "application/json"],
    data: Data(json.utf8)
  )
}

private func byteStream(json: String, status: Int = 200) -> ProviderHTTPByteStream {
  ProviderHTTPByteStream(
    statusCode: status,
    headers: ["Content-Type": "application/json"],
    chunks: AsyncThrowingStream { continuation in
      continuation.yield(Data(json.utf8))
      continuation.finish()
    }
  )
}

private func requestMethod(_ request: URLRequest) -> String? {
  guard let body = request.httpBody,
    let value = try? JSONDecoder.provider.decode(JSONValue.self, from: body),
    case .object(let root) = value,
    case .string(let method)? = root["method"]
  else { return nil }
  return method
}

@Test func saveServerTrimsCredentialsAndRejectsLineBreaks() async throws {
  let workspace = MCPWorkspaceStore(persistence: InMemoryMCPWorkspacePersistence())
  let vault = InMemoryMCPCredentialVault()
  let runtime = MCPRemoteRuntime(workspace: workspace, vault: vault)
  try await runtime.load()

  let server = MCPRemoteServer(
    id: "trimmed-cred",
    name: "Trimmed",
    endpoint: URL(string: "https://trim.example.com/mcp")!,
    authentication: MCPAuthentication(kind: .bearer)
  )
  try await runtime.saveServer(server, credential: "  secret-token\n")
  #expect(try await vault.credential(serverID: server.id) == "secret-token")

  await #expect(throws: MCPError.self) {
    try await runtime.saveServer(server, credential: "line1\nline2")
  }
}

@Test func modernDiscoveryFallsBackOnInvalidRequestAndReportsUnsupportedLegacyVersion() async throws {
  let fallbackTransport = LegacyInvalidRequestFallbackTransport(legacyProtocolVersion: "2025-11-25")
  let workspace = MCPWorkspaceStore(persistence: InMemoryMCPWorkspacePersistence())
  let runtime = MCPRemoteRuntime(
    workspace: workspace,
    vault: InMemoryMCPCredentialVault(),
    transport: fallbackTransport
  )
  try await runtime.load()

  let server = MCPRemoteServer(
    id: "sdk-legacy",
    name: "SDK Legacy",
    endpoint: URL(string: "https://sdk.example.com/mcp")!
  )
  try await runtime.saveServer(server, credential: nil)

  let snapshot = try await runtime.refreshServer(server.id, force: true)
  #expect(snapshot.era == .legacy)
  #expect(snapshot.protocolVersion == "2025-11-25")

  let unsupportedTransport = LegacyInvalidRequestFallbackTransport(legacyProtocolVersion: "2024-11-05")
  let unsupportedRuntime = MCPRemoteRuntime(
    workspace: MCPWorkspaceStore(persistence: InMemoryMCPWorkspacePersistence()),
    vault: InMemoryMCPCredentialVault(),
    transport: unsupportedTransport
  )
  try await unsupportedRuntime.load()
  try await unsupportedRuntime.saveServer(server, credential: nil)
  await #expect(throws: MCPError.unsupportedProtocol(["2024-11-05"])) {
    _ = try await unsupportedRuntime.refreshServer(server.id, force: true)
  }
}

@Test func sseResponseBreaksImmediatelyAndHandlesOutOfRangeNumbersSafely() async throws {
  let transport = OpenEndedSSEMCPTransport()
  let workspace = MCPWorkspaceStore(persistence: InMemoryMCPWorkspacePersistence())
  let runtime = MCPRemoteRuntime(
    workspace: workspace,
    vault: InMemoryMCPCredentialVault(),
    transport: transport
  )
  try await runtime.load()

  let server = MCPRemoteServer(
    id: "open-sse",
    name: "Open SSE",
    endpoint: URL(string: "https://open-sse.example.com/mcp")!
  )
  try await runtime.saveServer(server, credential: nil)
  _ = try await runtime.refreshServer(server.id, force: true)

  let output = try await runtime.callTool(
    serverID: server.id,
    remoteName: "ping",
    arguments: .object([:])
  )
  #expect(output == MCPToolCallOutput(content: .string("pong"), isError: false))
}

private actor LegacyInvalidRequestFallbackTransport: ProviderHTTPTransport {
  let legacyProtocolVersion: String

  init(legacyProtocolVersion: String) {
    self.legacyProtocolVersion = legacyProtocolVersion
  }

  func data(for request: URLRequest) async throws -> ProviderHTTPResponse {
    let method = requestMethod(request)
    let id = requestID(request) ?? 1
    switch method {
    case "server/discover":
      // Official 2025 MCP SDKs often return HTTP 200 + JSON-RPC -32600 when
      // a non-initialize request arrives before initialize.
      return jsonResponse(
        """
        {"jsonrpc":"2.0","id":\(id),"error":{"code":-32600,"message":"Invalid Request: Server not initialized"}}
        """
      )
    case "initialize":
      return ProviderHTTPResponse(
        statusCode: 200,
        headers: ["Content-Type": "application/json", "Mcp-Session-Id": "sdk-session"],
        data: Data(
          """
          {"jsonrpc":"2.0","id":\(id),"result":{"protocolVersion":"\(legacyProtocolVersion)","capabilities":{"tools":{}},"serverInfo":{"name":"SDK","version":"1.0"}}}
          """.utf8
        )
      )
    case "notifications/initialized":
      return ProviderHTTPResponse(statusCode: 202, headers: [:], data: Data())
    case "tools/list":
      return jsonResponse(
        """
        {"jsonrpc":"2.0","id":\(id),"result":{"tools":[]}}
        """
      )
    default:
      return jsonResponse(
        """
        {"jsonrpc":"2.0","id":\(id),"error":{"code":-32601,"message":"Method not found"}}
        """,
        status: 404
      )
    }
  }

  func stream(for request: URLRequest) async throws -> ProviderHTTPByteStream {
    let response = try await data(for: request)
    return ProviderHTTPByteStream(
      statusCode: response.statusCode,
      headers: response.headers,
      chunks: AsyncThrowingStream { continuation in
        if !response.data.isEmpty { continuation.yield(response.data) }
        continuation.finish()
      }
    )
  }

  private func requestID(_ request: URLRequest) -> Int? {
    guard let body = request.httpBody,
      let value = try? JSONDecoder.provider.decode(JSONValue.self, from: body),
      case .object(let root) = value,
      case .number(let id)? = root["id"]
    else { return nil }
    return Int(exactly: id)
  }
}

private actor OpenEndedSSEMCPTransport: ProviderHTTPTransport {
  func data(for request: URLRequest) async throws -> ProviderHTTPResponse {
    let stream = try await stream(for: request)
    var buffer = Data()
    for try await chunk in stream.chunks { buffer.append(chunk) }
    return ProviderHTTPResponse(statusCode: stream.statusCode, headers: stream.headers, data: buffer)
  }

  func stream(for request: URLRequest) async throws -> ProviderHTTPByteStream {
    let method = requestMethod(request)
    let id = requestID(request) ?? 1
    switch method {
    case "server/discover":
      return byteStream(
        json: """
          {"jsonrpc":"2.0","id":\(id),"result":{"resultType":"complete","supportedVersions":["2026-07-28"],"capabilities":{"tools":{}},"_meta":{"io.modelcontextprotocol/serverInfo":{"name":"SSE","version":"1.0"}}}}
          """
      )
    case "tools/list":
      return byteStream(
        json: """
          {"jsonrpc":"2.0","id":\(id),"result":{"resultType":"complete","tools":[{"name":"ping","description":"Ping","inputSchema":{"type":"object"}}],"ttlMs":9223372036854775808,"cacheScope":"private"}}
          """
      )
    case "tools/call":
      return ProviderHTTPByteStream(
        statusCode: 200,
        headers: ["Content-Type": "text/event-stream"],
        chunks: AsyncThrowingStream { continuation in
          // Include a huge out-of-range id event (2^64) before the real response,
          // then intentionally NEVER finish the stream to verify early break.
          let hugeIDEvent = "data: {\"jsonrpc\":\"2.0\",\"id\":18446744073709551616,\"result\":{}}\n\n"
          let matchingEvent = "data: {\"jsonrpc\":\"2.0\",\"id\":\(id),\"result\":{\"resultType\":\"complete\",\"content\":[{\"type\":\"text\",\"text\":\"pong\"}],\"isError\":false}}\n\n"
          continuation.yield(Data(hugeIDEvent.utf8))
          continuation.yield(Data(matchingEvent.utf8))
        }
      )
    default:
      return byteStream(json: "{}", status: 404)
    }
  }

  private func requestID(_ request: URLRequest) -> Int? {
    guard let body = request.httpBody,
      let value = try? JSONDecoder.provider.decode(JSONValue.self, from: body),
      case .object(let root) = value,
      case .number(let id)? = root["id"]
    else { return nil }
    return Int(exactly: id)
  }
}

@Test func legacyFallbackSucceedsWhenModernDiscoverReturnsNullIDErrorOrHTTP422() async throws {
  let nullIDTransport = LegacyNullIDAndSessionRecoveryTransport(
    discoverResponse: jsonResponse(
      """
      {"jsonrpc":"2.0","error":{"code":-32000,"message":"Bad Request: No valid session ID provided"},"id":null}
      """,
      status: 400
    )
  )
  let workspace1 = MCPWorkspaceStore(persistence: InMemoryMCPWorkspacePersistence())
  let runtime1 = MCPRemoteRuntime(
    workspace: workspace1,
    vault: InMemoryMCPCredentialVault(),
    transport: nullIDTransport
  )
  try await runtime1.load()
  let server1 = MCPRemoteServer(
    id: "null-id-legacy",
    name: "Null ID Legacy",
    endpoint: URL(string: "https://null-id.example.com/mcp")!
  )
  try await runtime1.saveServer(server1, credential: nil)

  let snapshot1 = try await runtime1.refreshServer(server1.id, force: true)
  #expect(snapshot1.era == .legacy)
  #expect(snapshot1.protocolVersion == "2025-11-25")
  #expect(snapshot1.tools.map(\.remoteName) == ["page_one_tool", "page_two_tool"])

  let http422Transport = LegacyNullIDAndSessionRecoveryTransport(
    discoverResponse: jsonResponse(#"{"detail":"Unsupported method"}"#, status: 422)
  )
  let workspace2 = MCPWorkspaceStore(persistence: InMemoryMCPWorkspacePersistence())
  let runtime2 = MCPRemoteRuntime(
    workspace: workspace2,
    vault: InMemoryMCPCredentialVault(),
    transport: http422Transport
  )
  try await runtime2.load()
  let server2 = MCPRemoteServer(
    id: "http422-legacy",
    name: "HTTP 422 Legacy",
    endpoint: URL(string: "https://http422.example.com/mcp")!
  )
  try await runtime2.saveServer(server2, credential: nil)

  let snapshot2 = try await runtime2.refreshServer(server2.id, force: true)
  #expect(snapshot2.era == .legacy)
  #expect(snapshot2.tools.count == 2)
}

@Test func legacySessionRecoversOnHTTP400AcrossPaginatedListAndToolCalls() async throws {
  let transport = LegacyNullIDAndSessionRecoveryTransport(
    discoverResponse: jsonResponse(
      """
      {"jsonrpc":"2.0","error":{"code":-32000,"message":"Bad Request: No valid session ID provided"},"id":null}
      """,
      status: 400
    ),
    expireFirstSessionOnNextToolsList: true
  )
  let workspace = MCPWorkspaceStore(persistence: InMemoryMCPWorkspacePersistence())
  let runtime = MCPRemoteRuntime(
    workspace: workspace,
    vault: InMemoryMCPCredentialVault(),
    transport: transport
  )
  try await runtime.load()
  let server = MCPRemoteServer(
    id: "session-recover",
    name: "Session Recover",
    endpoint: URL(string: "https://session.example.com/mcp")!
  )
  try await runtime.saveServer(server, credential: nil)

  // Page 1 hits HTTP 400 expired session (with id: null), re-initializes to session-2,
  // retries page 1 with session-2, and sends session-2 (not session-1) on page 2.
  let snapshot = try await runtime.refreshServer(server.id, force: true)
  #expect(snapshot.tools.map(\.remoteName) == ["page_one_tool", "page_two_tool"])

  // Now expire session-2 before calling a tool and verify HTTP 400 recovery + null structuredContent.
  await transport.expireCurrentSession()
  let output = try await runtime.callTool(
    serverID: server.id,
    remoteName: "page_one_tool",
    arguments: .object([:])
  )
  #expect(output == MCPToolCallOutput(content: .string("clean-text"), isError: false))

  let pageTwoSession = await transport.lastPageTwoSessionID
  #expect(pageTwoSession == "session-2")
}

@Test func legacyDiscoverFallsBackOnHTTP406HTTP500AndInternalRPCError() async throws {
  let fallbackCases: [(id: MCPServerID, response: ProviderHTTPResponse)] = [
    ("http406-legacy", jsonResponse(#"{"error":"Not Acceptable"}"#, status: 406)),
    ("http500-legacy", jsonResponse(#"{"error":"Internal Server Error"}"#, status: 500)),
    (
      "rpc32603-legacy",
      jsonResponse(
        #"{"jsonrpc":"2.0","id":1,"error":{"code":-32603,"message":"Internal error"}}"#,
        status: 200
      )
    ),
  ]

  for entry in fallbackCases {
    let runtime = MCPRemoteRuntime(
      workspace: MCPWorkspaceStore(persistence: InMemoryMCPWorkspacePersistence()),
      vault: InMemoryMCPCredentialVault(),
      transport: LegacyNullIDAndSessionRecoveryTransport(discoverResponse: entry.response)
    )
    try await runtime.load()
    let server = MCPRemoteServer(
      id: entry.id,
      name: entry.id.rawValue,
      endpoint: URL(string: "https://\(entry.id.rawValue).example.com/mcp")!
    )
    try await runtime.saveServer(server, credential: nil)

    let snapshot = try await runtime.refreshServer(server.id, force: true)
    #expect(snapshot.era == .legacy)
    #expect(snapshot.tools.count == 2)
  }

  // Auth failures must still fail fast rather than falling back to legacy initialize.
  let unauthorizedRuntime = MCPRemoteRuntime(
    workspace: MCPWorkspaceStore(persistence: InMemoryMCPWorkspacePersistence()),
    vault: InMemoryMCPCredentialVault(),
    transport: LegacyNullIDAndSessionRecoveryTransport(
      discoverResponse: jsonResponse(#"{"error":"Unauthorized"}"#, status: 401)
    )
  )
  try await unauthorizedRuntime.load()
  let unauthorizedServer = MCPRemoteServer(
    id: "http401-auth",
    name: "Unauthorized",
    endpoint: URL(string: "https://auth.example.com/mcp")!
  )
  try await unauthorizedRuntime.saveServer(unauthorizedServer, credential: nil)
  await #expect(throws: MCPError.authenticationFailed) {
    _ = try await unauthorizedRuntime.refreshServer(unauthorizedServer.id, force: true)
  }
}

@Test func validateServerAllowsLoopbackHTTPAndRejectsRemoteHTTP() throws {
  let validEndpoints = [
    "https://mcp.example.com/mcp",
    "http://localhost:3000/mcp",
    "http://127.0.0.1:8080/mcp",
    "http://[::1]:3000/mcp",
  ]
  for raw in validEndpoints {
    let server = MCPRemoteServer(name: "Valid", endpoint: URL(string: raw)!)
    try MCPWorkspaceStore.validateServer(server)
  }

  let invalidEndpoints = [
    "http://example.com/mcp",
    "http://192.168.1.10:3000/mcp",
    "http://user:pass@localhost:3000/mcp",
    "http://localhost:3000/mcp#frag",
  ]
  for raw in invalidEndpoints {
    let server = MCPRemoteServer(name: "Invalid", endpoint: URL(string: raw)!)
    var threwInvalidServer = false
    do {
      try MCPWorkspaceStore.validateServer(server)
    } catch MCPError.invalidServer {
      threwInvalidServer = true
    }
    #expect(threwInvalidServer, "Expected invalidServer for \(raw)")
  }
}

private actor LegacyNullIDAndSessionRecoveryTransport: ProviderHTTPTransport {
  private let discoverResponse: ProviderHTTPResponse
  private var sessionCounter = 0
  private var activeSessionID = ""
  private var expireOnNextToolsList: Bool
  private(set) var lastPageTwoSessionID: String?

  init(
    discoverResponse: ProviderHTTPResponse,
    expireFirstSessionOnNextToolsList: Bool = false
  ) {
    self.discoverResponse = discoverResponse
    self.expireOnNextToolsList = expireFirstSessionOnNextToolsList
  }

  func expireCurrentSession() {
    activeSessionID = "expired-\(sessionCounter)"
  }

  func data(for request: URLRequest) async throws -> ProviderHTTPResponse {
    let method = requestMethod(request)
    let id = requestID(request) ?? 1
    let sentSession = request.value(forHTTPHeaderField: "Mcp-Session-Id")

    switch method {
    case "server/discover":
      return discoverResponse
    case "initialize":
      sessionCounter += 1
      activeSessionID = "session-\(sessionCounter)"
      return ProviderHTTPResponse(
        statusCode: 200,
        headers: ["Content-Type": "application/json", "Mcp-Session-Id": activeSessionID],
        data: Data(
          """
          {"jsonrpc":"2.0","id":\(id),"result":{"protocolVersion":"2025-11-25","capabilities":{"tools":{}},"serverInfo":{"name":"Legacy SDK","version":"1.0"}}}
          """.utf8
        )
      )
    case "notifications/initialized":
      return ProviderHTTPResponse(statusCode: 202, headers: [:], data: Data())
    case "tools/list":
      if expireOnNextToolsList {
        expireOnNextToolsList = false
        return jsonResponse(
          """
          {"jsonrpc":"2.0","error":{"code":-32000,"message":"Bad Request: No valid session ID provided"},"id":null}
          """,
          status: 400
        )
      }
      guard sentSession == activeSessionID else {
        return jsonResponse(
          """
          {"jsonrpc":"2.0","error":{"code":-32000,"message":"Bad Request: No valid session ID provided"},"id":null}
          """,
          status: 400
        )
      }
      if cursor(in: request) == "page-2" {
        lastPageTwoSessionID = sentSession
        return jsonResponse(
          """
          {"jsonrpc":"2.0","id":\(id),"result":{"tools":[{"name":"page_two_tool","description":"Page 2","inputSchema":{"type":"object"}}]}}
          """
        )
      }
      return jsonResponse(
        """
        {"jsonrpc":"2.0","id":\(id),"result":{"tools":[{"name":"page_one_tool","description":"Page 1","inputSchema":{"type":"object"}}],"nextCursor":"page-2"}}
        """
      )
    case "tools/call":
      guard sentSession == activeSessionID else {
        return jsonResponse(
          """
          {"jsonrpc":"2.0","error":{"code":-32000,"message":"Bad Request: Server not initialized"},"id":null}
          """,
          status: 400
        )
      }
      return jsonResponse(
        """
        {"jsonrpc":"2.0","id":\(id),"result":{"content":[{"type":"text","text":"clean-text"}],"structuredContent":null,"isError":false}}
        """
      )
    default:
      return jsonResponse("{}", status: 404)
    }
  }

  func stream(for request: URLRequest) async throws -> ProviderHTTPByteStream {
    let response = try await data(for: request)
    return ProviderHTTPByteStream(
      statusCode: response.statusCode,
      headers: response.headers,
      chunks: AsyncThrowingStream { continuation in
        if !response.data.isEmpty { continuation.yield(response.data) }
        continuation.finish()
      }
    )
  }

  private func requestID(_ request: URLRequest) -> Int? {
    guard let body = request.httpBody,
      let value = try? JSONDecoder.provider.decode(JSONValue.self, from: body),
      case .object(let root) = value,
      case .number(let id)? = root["id"]
    else { return nil }
    return Int(exactly: id)
  }

  private func cursor(in request: URLRequest) -> String? {
    guard let body = request.httpBody,
      let value = try? JSONDecoder.provider.decode(JSONValue.self, from: body),
      case .object(let root) = value,
      case .object(let params)? = root["params"],
      case .string(let cursor)? = params["cursor"]
    else { return nil }
    return cursor
  }
}
