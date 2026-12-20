import Foundation
import Testing

@testable import BYOKchatProviderCore

@Suite("Bundled MCP server catalog")
struct MCPServerCatalogTests {
  @Test("Bundled MCPServerCatalog.json decodes and passes validation")
  func bundledCatalogDecodes() throws {
    let catalog = try #require(MCPServerCatalog.bundled)
    #expect(catalog.schemaVersion == MCPServerCatalog.supportedSchemaVersion)
    #expect(catalog.revision > 0)
    #expect(!catalog.version.isEmpty)
    #expect(catalog.categories.count == 4)
    #expect(catalog.servers.count == 14)

    let sections = catalog.sections()
    #expect(sections.count == catalog.categories.count)
    #expect(sections.reduce(0) { $0 + $1.servers.count } == catalog.servers.count)

    let deepWiki = try #require(catalog.entry(id: "deepwiki"))
    #expect(deepWiki.authentication.kind == .none)
    #expect(deepWiki.authenticationBadgeTitle == "No auth")

    let github = try #require(catalog.entry(id: "github"))
    #expect(github.authentication.kind == .bearer)
    #expect(github.authenticationBadgeTitle == "Bearer")
  }

  @Test("Search filters across name, alias, host, category, and auth")
  func searchFiltering() throws {
    let catalog = try #require(MCPServerCatalog.bundled)

    let aliasMatches = catalog.sections(matching: "postgres").flatMap(\.servers).map(\.id)
    #expect(aliasMatches.contains("supabase"))
    #expect(aliasMatches.contains("neon"))

    let hostMatches = catalog.sections(matching: "githubcopilot.com").flatMap(\.servers).map(\.id)
    #expect(hostMatches == ["github"])

    let noAuthMatches = catalog.sections(matching: "No auth").flatMap(\.servers)
    #expect(!noAuthMatches.isEmpty)
    #expect(noAuthMatches.allSatisfy { $0.authentication.kind == .none })

    let categoryMatches = catalog.sections(matching: "Work & Finance").flatMap(\.servers).map(\.id)
    #expect(categoryMatches == ["linear", "stripe"])

    #expect(catalog.sections(matching: "definitely-not-a-server").isEmpty)
  }

  @Test("Endpoint matching normalizes trailing slash, host case, default port, and query")
  func endpointMatching() throws {
    let catalog = try #require(MCPServerCatalog.bundled)
    let supabase = try #require(catalog.entry(id: "supabase"))
    let tavily = try #require(catalog.entry(id: "tavily"))

    let configuredSupabase = MCPRemoteServer(
      name: "My Supabase",
      endpoint: URL(string: "HTTPS://MCP.SUPABASE.COM:443/mcp/?read_only=true")!,
      authentication: MCPAuthentication(kind: .bearer)
    )
    let configuredTavily = MCPRemoteServer(
      name: "Tavily",
      endpoint: URL(string: "https://mcp.tavily.com/mcp")!,
      authentication: MCPAuthentication(kind: .bearer)
    )

    #expect(
      catalog.matchingConfiguredServer(
        for: supabase,
        in: [configuredSupabase, configuredTavily]
      )?.id == configuredSupabase.id
    )
    #expect(
      catalog.matchingConfiguredServer(
        for: tavily,
        in: [configuredSupabase, configuredTavily]
      )?.id == configuredTavily.id
    )
  }

  @Test("Validation rejects malformed catalogs")
  func validationRejectsMalformedCatalogs() throws {
    let bundled = try #require(MCPServerCatalog.bundled)
    let encoder = JSONEncoder()

    var wrongSchema = bundled
    wrongSchema.schemaVersion = 99
    #expect(try MCPServerCatalog.decode(encoder.encode(wrongSchema)) == nil)

    var unknownCategory = bundled
    unknownCategory.servers[0].categoryID = "does-not-exist"
    #expect(try MCPServerCatalog.decode(encoder.encode(unknownCategory)) == nil)

    var duplicateID = bundled
    duplicateID.servers[1].id = duplicateID.servers[0].id
    #expect(try MCPServerCatalog.decode(encoder.encode(duplicateID)) == nil)

    var insecureRemote = bundled
    insecureRemote.servers[0].endpoint = URL(string: "http://example.com/mcp")!
    #expect(try MCPServerCatalog.decode(encoder.encode(insecureRemote)) == nil)

    var missingCustomHeader = bundled
    missingCustomHeader.servers[0].authentication = MCPAuthentication(kind: .customHeader, headerName: nil)
    #expect(try MCPServerCatalog.decode(encoder.encode(missingCustomHeader)) == nil)

    var forbiddenAdditionalHeader = bundled
    forbiddenAdditionalHeader.servers[0].additionalHeaders = ["Authorization": "Bearer leak"]
    #expect(try MCPServerCatalog.decode(encoder.encode(forbiddenAdditionalHeader)) == nil)
  }

  @Test("Every bundled catalog server resolves to a monochrome logo asset")
  func bundledCatalogLogoAssets() throws {
    let catalog = try #require(MCPServerCatalog.bundled)
    for entry in catalog.servers {
      let assetName = MCPServerLogoCatalog.assetName(for: entry)
      #expect(assetName != nil, "Expected logo asset for \(entry.id)")
    }

    #expect(
      MCPServerLogoCatalog.assetName(for: try #require(catalog.entry(id: "huggingface")))
        == "provider.huggingface"
    )
    #expect(
      MCPServerLogoCatalog.assetName(for: try #require(catalog.entry(id: "github")))
        == "mcp.github"
    )
  }

  @Test("Configured remote servers match catalog logos by endpoint or host and fall back cleanly")
  func configuredServerLogoMatching() {
    let supabaseReadOnly = MCPRemoteServer(
      name: "Production DB",
      endpoint: URL(string: "HTTPS://MCP.SUPABASE.COM:443/mcp/?read_only=true")!,
      authentication: MCPAuthentication(kind: .bearer)
    )
    #expect(MCPServerLogoCatalog.assetName(for: supabaseReadOnly) == "mcp.supabase")

    let customNeonEndpoint = MCPRemoteServer(
      name: "Neon Staging",
      endpoint: URL(string: "https://staging.mcp.neon.tech/v2")!,
      authentication: MCPAuthentication(kind: .bearer)
    )
    #expect(MCPServerLogoCatalog.assetName(for: customNeonEndpoint) == "mcp.neon")

    let customServer = MCPRemoteServer(
      name: "Internal Tools",
      endpoint: URL(string: "https://mcp.internal.example.com/mcp")!,
      authentication: MCPAuthentication(kind: .bearer)
    )
    #expect(MCPServerLogoCatalog.assetName(for: customServer) == nil)
  }
}
