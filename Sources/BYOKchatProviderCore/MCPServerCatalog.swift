import Foundation

/// Curated catalog of popular remote Streamable HTTP MCP servers bundled with
/// BYOKchatProviderCore (structured with schemaVersion & revision for future
/// Layer 2 remote catalog updates).
public struct MCPServerCatalog: Codable, Sendable, Equatable {
  public static let supportedSchemaVersion = 1
  public static let maxPayloadBytes = 1 * 1_024 * 1_024

  public var schemaVersion: Int
  public var revision: Int
  public var version: String
  public var generatedAt: String
  public var categories: [Category]
  public var servers: [Entry]

  public init(
    schemaVersion: Int = MCPServerCatalog.supportedSchemaVersion,
    revision: Int,
    version: String,
    generatedAt: String,
    categories: [Category],
    servers: [Entry]
  ) {
    self.schemaVersion = schemaVersion
    self.revision = revision
    self.version = version
    self.generatedAt = generatedAt
    self.categories = categories
    self.servers = servers
  }

  public struct Category: Codable, Sendable, Equatable, Hashable, Identifiable {
    public var id: String
    public var title: String
    public var symbolName: String

    public init(id: String, title: String, symbolName: String) {
      self.id = id
      self.title = title
      self.symbolName = symbolName
    }
  }

  public struct Entry: Codable, Sendable, Equatable, Hashable, Identifiable {
    public var id: String
    public var name: String
    public var categoryID: String
    public var summary: String
    public var endpoint: URL
    public var authentication: MCPAuthentication
    public var additionalHeaders: [String: String]
    public var documentationURL: URL?
    public var credentialNote: String?
    public var aliases: [String]

    private enum CodingKeys: String, CodingKey {
      case id
      case name
      case categoryID
      case summary
      case endpoint
      case authentication
      case additionalHeaders
      case documentationURL
      case credentialNote
      case aliases
    }

    public init(
      id: String,
      name: String,
      categoryID: String,
      summary: String,
      endpoint: URL,
      authentication: MCPAuthentication = .init(),
      additionalHeaders: [String: String] = [:],
      documentationURL: URL? = nil,
      credentialNote: String? = nil,
      aliases: [String] = []
    ) {
      self.id = id
      self.name = name
      self.categoryID = categoryID
      self.summary = summary
      self.endpoint = endpoint
      self.authentication = authentication
      self.additionalHeaders = additionalHeaders
      self.documentationURL = documentationURL
      self.credentialNote = credentialNote
      self.aliases = aliases
    }

    public init(from decoder: Decoder) throws {
      let container = try decoder.container(keyedBy: CodingKeys.self)
      id = try container.decode(String.self, forKey: .id)
      name = try container.decode(String.self, forKey: .name)
      categoryID = try container.decode(String.self, forKey: .categoryID)
      summary = try container.decode(String.self, forKey: .summary)
      endpoint = try container.decode(URL.self, forKey: .endpoint)
      authentication = try container.decodeIfPresent(MCPAuthentication.self, forKey: .authentication)
        ?? .init()
      additionalHeaders = try container.decodeIfPresent([String: String].self, forKey: .additionalHeaders)
        ?? [:]
      documentationURL = try container.decodeIfPresent(URL.self, forKey: .documentationURL)
      credentialNote = try container.decodeIfPresent(String.self, forKey: .credentialNote)
      aliases = try container.decodeIfPresent([String].self, forKey: .aliases) ?? []
    }

    public var authenticationDisplayName: String {
      switch authentication.kind {
      case .none:
        "None"
      case .bearer:
        "Bearer Token"
      case .customHeader:
        if let headerName = authentication.headerName, !headerName.isEmpty {
          "Custom Header (\(headerName))"
        } else {
          "Custom Header"
        }
      }
    }

    public var authenticationBadgeTitle: String {
      switch authentication.kind {
      case .none:
        "No auth"
      case .bearer:
        "Bearer"
      case .customHeader:
        "API key"
      }
    }

    public var endpointDisplayHost: String {
      guard let host = endpoint.host, !host.isEmpty else {
        return endpoint.absoluteString
      }
      if let port = endpoint.port {
        let scheme = endpoint.scheme?.lowercased()
        let isDefaultPort = (scheme == "https" && port == 443) || (scheme == "http" && port == 80)
        if !isDefaultPort {
          return "\(host):\(port)"
        }
      }
      return host
    }

    public func matches(server: MCPRemoteServer) -> Bool {
      MCPServerCatalog.normalizedEndpointKey(for: endpoint)
        == MCPServerCatalog.normalizedEndpointKey(for: server.endpoint)
    }

    public func matchesSearch(_ query: String, categoryTitle: String? = nil) -> Bool {
      let trimmed = query.trimmingCharacters(in: .whitespacesAndNewlines)
      guard !trimmed.isEmpty else { return true }
      if name.localizedCaseInsensitiveContains(trimmed)
        || summary.localizedCaseInsensitiveContains(trimmed)
        || endpoint.absoluteString.localizedCaseInsensitiveContains(trimmed)
        || authenticationDisplayName.localizedCaseInsensitiveContains(trimmed)
        || authenticationBadgeTitle.localizedCaseInsensitiveContains(trimmed)
      {
        return true
      }
      if let categoryTitle, categoryTitle.localizedCaseInsensitiveContains(trimmed) {
        return true
      }
      if let credentialNote, credentialNote.localizedCaseInsensitiveContains(trimmed) {
        return true
      }
      return aliases.contains { $0.localizedCaseInsensitiveContains(trimmed) }
    }
  }

  public struct CategorySection: Sendable, Equatable, Identifiable {
    public var category: Category
    public var servers: [Entry]

    public var id: String { category.id }

    public init(category: Category, servers: [Entry]) {
      self.category = category
      self.servers = servers
    }
  }

  public static let bundled: MCPServerCatalog? = {
    guard let url = Bundle.module.url(forResource: "MCPServerCatalog", withExtension: "json"),
      let data = try? Data(contentsOf: url)
    else { return nil }
    return decode(data)
  }()

  public static func decode(_ data: Data) -> MCPServerCatalog? {
    guard data.count <= maxPayloadBytes,
      let catalog = try? JSONDecoder().decode(Self.self, from: data),
      catalog.isValid
    else { return nil }
    return catalog
  }

  public var isValid: Bool {
    guard schemaVersion == Self.supportedSchemaVersion,
      revision > 0,
      !version.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty,
      !generatedAt.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty,
      !categories.isEmpty,
      !servers.isEmpty
    else { return false }

    var categoryIDs: Set<String> = []
    for category in categories {
      guard !category.id.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty,
        !category.title.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty,
        !category.symbolName.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty,
        categoryIDs.insert(category.id).inserted
      else { return false }
    }

    var serverIDs: Set<String> = []
    for server in servers {
      guard !server.id.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty,
        !server.name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty,
        !server.summary.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty,
        categoryIDs.contains(server.categoryID),
        serverIDs.insert(server.id).inserted,
        Self.isValidEndpoint(server.endpoint),
        Self.isValidAuthentication(server.authentication),
        Self.isValidAdditionalHeaders(server.additionalHeaders, authentication: server.authentication)
      else { return false }

      if let documentationURL = server.documentationURL,
        !Self.isValidDocumentationURL(documentationURL)
      {
        return false
      }
    }

    return true
  }

  public func category(for id: String) -> Category? {
    categories.first { $0.id == id }
  }

  public func entry(id: String) -> Entry? {
    servers.first { $0.id == id }
  }

  public func sections(matching query: String = "") -> [CategorySection] {
    categories.compactMap { category in
      let matchingServers = servers.filter { server in
        server.categoryID == category.id
          && server.matchesSearch(query, categoryTitle: category.title)
      }
      guard !matchingServers.isEmpty else { return nil }
      return CategorySection(category: category, servers: matchingServers)
    }
  }

  public func matchingConfiguredServer(
    for entry: Entry,
    in configuredServers: [MCPRemoteServer]
  ) -> MCPRemoteServer? {
    configuredServers.first { entry.matches(server: $0) }
  }

  public static func normalizedEndpointKey(for url: URL) -> String {
    guard let components = URLComponents(url: url, resolvingAgainstBaseURL: false),
      let scheme = components.scheme?.lowercased(),
      let host = components.host?.lowercased(),
      !host.isEmpty
    else {
      return url.absoluteString.lowercased()
    }

    var portSuffix = ""
    if let port = components.port {
      let isDefault = (scheme == "https" && port == 443) || (scheme == "http" && port == 80)
      if !isDefault {
        portSuffix = ":\(port)"
      }
    }

    var path = components.path
    while path.count > 1 && path.hasSuffix("/") {
      path.removeLast()
    }
    if path == "/" {
      path = ""
    }

    return "\(scheme)://\(host)\(portSuffix)\(path)"
  }

  private static func isValidEndpoint(_ url: URL) -> Bool {
    guard let scheme = url.scheme?.lowercased(),
      let host = url.host,
      !host.isEmpty,
      url.user == nil,
      url.password == nil,
      url.fragment == nil
    else { return false }
    return scheme == "https" || (scheme == "http" && ProviderHTTP.isLoopbackHost(host))
  }

  private static func isValidDocumentationURL(_ url: URL) -> Bool {
    guard let scheme = url.scheme?.lowercased(),
      scheme == "https",
      let host = url.host,
      !host.isEmpty,
      url.user == nil,
      url.password == nil
    else { return false }
    return true
  }

  private static func isValidAuthentication(_ authentication: MCPAuthentication) -> Bool {
    switch authentication.kind {
    case .none, .bearer:
      return authentication.headerName?.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ?? true
    case .customHeader:
      guard let headerName = authentication.headerName?.trimmingCharacters(in: .whitespacesAndNewlines),
        !headerName.isEmpty
      else { return false }
      return HTTPHeaderValidator.isValidName(headerName)
        && !ProviderHTTP.isForbiddenCustomHeader(headerName)
    }
  }

  private static func isValidAdditionalHeaders(
    _ headers: [String: String],
    authentication: MCPAuthentication
  ) -> Bool {
    guard !headers.isEmpty else { return true }
    let policy = HTTPHeaderValidationPolicy.mcp(
      authenticationHeader: authentication.kind == .customHeader ? authentication.headerName : nil
    )
    var seenNames: [String] = []
    for (name, value) in headers {
      do {
        let validated = try HTTPHeaderValidator.validateEntry(
          name: name,
          value: value,
          existingNames: seenNames,
          policy: policy
        )
        seenNames.append(validated.name)
      } catch {
        return false
      }
    }
    return true
  }
}
