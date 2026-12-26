# Remote MCP (Model Context Protocol)

Official documentation for BYOKchat's remote MCP client implementation across **shared core (`BYOKchatProviderCore`)**, **iOS (`BYOKchat`)**, and **macOS (`BYOKmac`)**.

> **Related:** [Architecture & Repository Overview](./architecture.md) · [Built-In Client Tools](./built-in-tools.md) · [Reasoning & Tool-Call Timeline Design](./reasoning-timeline-design.md) · [Local Notifications](./local-notifications.md)

---

## 1. Supported Transport & Protocol Versions

Because both `BYOKchat` (iOS) and `BYOKmac` (macOS App Store sandbox) disallow spawning local subprocesses (`stdio`), BYOKchat connects exclusively to **remote HTTP MCP servers** over Streamable HTTP.

Implemented in [MCPRemoteRuntime.swift](../Packages/BYOKchatProviderCore/Sources/BYOKchatProviderCore/MCPRemoteRuntime.swift) and [MCPHTTPTransport.swift](../Packages/BYOKchatProviderCore/Sources/BYOKchatProviderCore/MCPHTTPTransport.swift):

- **Modern protocol era (`MCPProtocolEra.modern`):** `2026-07-28` (probes `server/discover` first; automatically falls back on `400`/`404`/`405`/`501` without flagging a failure in telemetry).
- **Legacy Streamable HTTP era (`MCPProtocolEra.legacy`):** `2025-11-25`, `2025-06-18`, `2025-03-26`.
- **Unsupported transports:** Deprecated HTTP+SSE MCP transport is explicitly rejected (`MCPError.unsupportedLegacyTransport`), and local `stdio` servers are not supported.
- **Response size limits:** **1 MB** max for `server/discover` (`MCPHTTPTransport.maximumDiscoverResponseBytes`) and **16 MB** max for runtime responses (`MCPRemoteRuntime.maximumResponseBytes`).
- **Authentication (`MCPAuthenticationKind` in [MCPTypes.swift](../Packages/BYOKchatProviderCore/Sources/BYOKchatProviderCore/MCPTypes.swift)):** `none`, `bearer`, or `customHeader` (with custom header name), plus optional static `additionalHeaders` validated by `HTTPHeaderValidation`.

---

## 2. Server Catalog, Storage & Credentials

### Curated Server Catalog ([MCPServerCatalog.swift](../Packages/BYOKchatProviderCore/Sources/BYOKchatProviderCore/MCPServerCatalog.swift))
- Bundled in [MCPServerCatalog.json](../Packages/BYOKchatProviderCore/Sources/BYOKchatProviderCore/Resources/MCPServerCatalog.json) (`schemaVersion = 1`, max **1 MB** payload).
- Ships **14 curated remote MCP servers** across **4 categories** (*Docs & Knowledge*, *Search & Data*, *Developer & Cloud*, *Work & Finance*), each with endpoint, auth metadata, documentation URL, credential note, search aliases, and logo asset mapping (`MCPServerLogoCatalog`).
- Validated in CI by [validate_mcp_server_catalog.py](../scripts/validate_mcp_server_catalog.py).

### Local Workspace & Keychain Credentials
- **Workspace persistence ([MCPWorkspace.swift](../Packages/BYOKchatProviderCore/Sources/BYOKchatProviderCore/MCPWorkspace.swift)):** Stored at `BYOKStorageLayout.mcpServersFile` (`mcp-servers-v1.json`, `MCPWorkspaceState.currentSchemaVersion = 1`) holding server definitions (`MCPRemoteServer`), cached discovery snapshots (`MCPServerSnapshot` with freshness `expiresAt`), and per-conversation tool configurations (`MCPChatToolConfiguration`).
- **Keychain storage ([MCPCredentialVault.swift](../Packages/BYOKchatProviderCore/Sources/BYOKchatProviderCore/MCPCredentialVault.swift)):** Secrets are stored via `KeychainMCPCredentialVault` under service `com.hoangbkit.byokchat.mcp.credentials` (`kSecAttrAccessibleAfterFirstUnlockThisDeviceOnly`) and are **never** exported in `.byokchat` backups ([backup-restore.md](./backup-restore.md)).

---

## 3. Tool Namespacing, Permissions & Composition

### Tool Composition & Namespacing
- **`MCPConversationToolRuntime` ([MCPConversationToolRuntime.swift](../Packages/BYOKchatProviderCore/Sources/BYOKchatProviderCore/MCPConversationToolRuntime.swift)):** Composes `BuiltInToolRuntime` (local built-in tools) alongside enabled remote MCP servers and sorts all exposed tool definitions deterministically by name for prompt-cache stability ([prompt-caching.md](./prompt-caching.md)). Local tool names take precedence over colliding remote names.
- **Deterministic safe names (`MCPToolNamespace` in [MCPTypes.swift](../Packages/BYOKchatProviderCore/Sources/BYOKchatProviderCore/MCPTypes.swift)):** Maps each `(serverID, remoteName)` to a stable ≤**64-character** ASCII identifier (`<serverNamespace><sanitizedRemoteName>_<8-hex-hash>`) accepted across OpenAI, Anthropic, and Gemini tool schemas.
- **Header bindings (`MCPToolHeaderMapper` in [MCPToolHeaders.swift](../Packages/BYOKchatProviderCore/Sources/BYOKchatProviderCore/MCPToolHeaders.swift)):** Supports mapping declared tool input properties (`MCPHeaderBinding`) to outbound HTTP headers on `tools/call`.
- **Web-search coexistence detection:** `MCPChatToolConfiguration.hasActiveWebSearchTool(...)` ([MCPChatToolTypes.swift](../Packages/BYOKchatProviderCore/Sources/BYOKchatProviderCore/MCPChatToolTypes.swift)) detects when an enabled MCP server exposes active search tools alongside native Web Search so the UI can surface a non-blocking hint.

### Per-Chat Enablement, Project Inheritance & Approval Policies
- **Global + per-chat gating:** A server's tools are exposed to a conversation only when `server.isEnabled == true` **and** the server is enabled in the chat's effective `MCPChatToolConfiguration` (with tools not set to `.disabled`).
- **Project inheritance ([MCPWorkspace.swift](../Packages/BYOKchatProviderCore/Sources/BYOKchatProviderCore/MCPWorkspace.swift)):** Conversations belonging to a Project inherit the Project's MCP tool configuration unless overridden at the conversation level.
- **Per-tool permission policies (`ChatToolPermissionPolicy`):**
  - `ask` (**default**) — pauses execution and presents an interactive approval card (`MCPToolApprovalCenter` / `MCPToolApprovalRequest`) showing tool metadata, arguments, and optional `readOnlyHint` / `destructiveHint`. User decisions (`MCPToolApprovalDecision`): **Allow Once**, **Always Allow** (persists `.alwaysAllow` for that tool), or **Deny**.
  - `alwaysAllow` — executes without prompting.
  - `disabled` — hides the tool from `availableTools` for that chat.
- **Starter Preview & Temporary Quick Chat:** Remote MCP tools are disabled in both Starter Preview and macOS Temporary Quick Chat.

---

## 4. Interactive Elicitations & Notifications

- **Elicitations (`MCPElicitationCenter` in [MCPChatToolTypes.swift](../Packages/BYOKchatProviderCore/Sources/BYOKchatProviderCore/MCPChatToolTypes.swift)):** When a remote MCP server requests interactive user input during a tool call (`MCPElicitationMode`: `.form` with typed `MCPElicitationField`s or `.url`), execution pauses and surfaces an interactive SwiftUI card inside the native transcript (`BlockKind.interactiveCard` in [chat-renderer.md](./chat-renderer.md)), bounded to `maxInputRequiredRounds = 10` interactive rounds per tool call.
- **Local notifications:** Pending approvals and elicitations trigger `.actionRequired` local notifications when the user is unfocused/in background, and automatically clear (`byok.mcp.<requestID>`) once resolved or cancelled ([local-notifications.md](./local-notifications.md)).
- **Telemetry:** [MCPTransportTelemetry.swift](../Packages/BYOKchatProviderCore/Sources/BYOKchatProviderCore/Telemetry/MCPTransportTelemetry.swift) and [ChatToolTelemetry.swift](../Packages/BYOKchatProviderCore/Sources/BYOKchatProviderCore/Telemetry/ChatToolTelemetry.swift) record local timing, status, interactive round counts, elicitation counts, and approval decisions without logging secrets or tool payloads.

---

## 5. Key Source & Test Files

- **Core:**
  - [MCPTypes.swift](../Packages/BYOKchatProviderCore/Sources/BYOKchatProviderCore/MCPTypes.swift), [MCPChatToolTypes.swift](../Packages/BYOKchatProviderCore/Sources/BYOKchatProviderCore/MCPChatToolTypes.swift), [MCPToolHeaders.swift](../Packages/BYOKchatProviderCore/Sources/BYOKchatProviderCore/MCPToolHeaders.swift)
  - [MCPRemoteRuntime.swift](../Packages/BYOKchatProviderCore/Sources/BYOKchatProviderCore/MCPRemoteRuntime.swift), [MCPHTTPTransport.swift](../Packages/BYOKchatProviderCore/Sources/BYOKchatProviderCore/MCPHTTPTransport.swift)
  - [MCPWorkspace.swift](../Packages/BYOKchatProviderCore/Sources/BYOKchatProviderCore/MCPWorkspace.swift), [MCPConversationToolRuntime.swift](../Packages/BYOKchatProviderCore/Sources/BYOKchatProviderCore/MCPConversationToolRuntime.swift)
  - [MCPServerCatalog.swift](../Packages/BYOKchatProviderCore/Sources/BYOKchatProviderCore/MCPServerCatalog.swift), [MCPServerCatalog.json](../Packages/BYOKchatProviderCore/Sources/BYOKchatProviderCore/Resources/MCPServerCatalog.json), [MCPCredentialVault.swift](../Packages/BYOKchatProviderCore/Sources/BYOKchatProviderCore/MCPCredentialVault.swift)
- **iOS & macOS UI:**
  - iOS: [MCPSettingsViews.swift](../BYOKchat/Features/Settings/MCPSettingsViews.swift), [AppModel.swift](../BYOKchat/App/AppModel.swift)
  - macOS: [MacMCPModel.swift](../BYOKmac/App/MacMCPModel.swift), [MacMCPViews.swift](../BYOKmac/App/MacMCPViews.swift)
- **Tests:**
  - Core: `MCPRemoteRuntimeTests`, `MCPHTTPTransportTests`, `MCPChatToolRuntimeTests`, `MCPInputRequiredTests`, `MCPServerCatalogTests`, `MCPWorkspaceTransactionTests`, `MCPChatPortabilityTests`, `MCPDataPortabilityTests`, `ToolMCPTelemetryTests` under [BYOKchatProviderCoreTests/](../Packages/BYOKchatProviderCore/Tests/BYOKchatProviderCoreTests)
  - macOS: [MacMCPModelTests.swift](../Tests/BYOKmacTests/MacMCPModelTests.swift)
