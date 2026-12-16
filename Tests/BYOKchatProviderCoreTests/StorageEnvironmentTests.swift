import Foundation
import Testing

@testable import BYOKchatProviderCore

@Suite("Shared storage environment")
struct StorageEnvironmentTests {
  @Test("Canonical layout is target-independent")
  func canonicalLayout() {
    let root = URL(fileURLWithPath: "/tmp/byok-storage", isDirectory: true)
    let layout = BYOKStorageLayout(rootDirectory: root)

    #expect(layout.providersFile.lastPathComponent == "providers-v1.json")
    #expect(layout.conversationsDirectory.lastPathComponent == "conversations-v1")
    #expect(layout.libraryFile.lastPathComponent == "library-v1.json")
    #expect(layout.projectsFile.lastPathComponent == "projects-v1.json")
    #expect(layout.mcpServersFile.lastPathComponent == "mcp-servers-v1.json")
    #expect(layout.filesDirectory.lastPathComponent == "files-v1")
    #expect(layout.searchDirectory.lastPathComponent == "search-v1")
    #expect(layout.searchIndexDatabaseFile.lastPathComponent == "conversations-fts.sqlite")
  }

  @Test("Telemetry database path comes from host environment")
  func telemetryDatabasePath() {
    let root = URL(fileURLWithPath: "/tmp/byok-storage", isDirectory: true)
    let telemetry = URL(fileURLWithPath: "/tmp/byok-telemetry", isDirectory: true)
    let environment = BYOKStorageEnvironment(
      rootDirectory: root,
      userDefaultsSuiteName: nil,
      credentialService: "test.credentials",
      mcpCredentialService: "test.mcp.credentials",
      telemetryDirectory: telemetry
    )

    #expect(
      environment.telemetryDatabaseURL
        == telemetry.appendingPathComponent("telemetry.sqlite", isDirectory: false)
    )
  }

  @Test("Schema-less library workspace migrates to schema one")
  func migratesLegacyLibraryWorkspace() throws {
    let input = try JSONSerialization.data(withJSONObject: [:])
    let output = try BYOKStorageBootstrap.migrateDataForTesting(
      input,
      kind: .library,
      currentSchemaVersion: 1
    )
    let object = try #require(JSONSerialization.jsonObject(with: output) as? [String: Any])
    #expect((object["schemaVersion"] as? NSNumber)?.intValue == 1)
    #expect((object["entries"] as? [Any])?.isEmpty == true)
    #expect((object["tombstones"] as? [String: Any])?.isEmpty == true)
  }

  @Test("Newer workspace is rejected without mutation")
  func rejectsNewerWorkspace() throws {
    let input = Data("{\"schemaVersion\":2,\"entries\":[],\"tombstones\":{}}".utf8)
    #expect(throws: BYOKStorageMigrationError.self) {
      _ = try BYOKStorageBootstrap.migrateDataForTesting(
        input,
        kind: .library,
        currentSchemaVersion: 1
      )
    }
  }

  @Test("Shared permanent workspace reset deletes root contents and recreates empty root")
  func resetWorkspaceDeletePermanently() async throws {
    let container = FileManager.default.temporaryDirectory
      .appendingPathComponent("byok-reset-delete-\(UUID().uuidString)", isDirectory: true)
    defer { try? FileManager.default.removeItem(at: container) }

    let root = container.appendingPathComponent("BYOKchat", isDirectory: true)
    let telemetry = container.appendingPathComponent("Telemetry", isDirectory: true)
    let environment = BYOKStorageEnvironment(
      rootDirectory: root,
      userDefaultsSuiteName: "test.reset.delete.\(UUID().uuidString)",
      credentialService: "test.reset.delete.cred.\(UUID().uuidString)",
      mcpCredentialService: "test.reset.delete.mcp.\(UUID().uuidString)",
      telemetryDirectory: telemetry
    )

    let layout = environment.layout
    try FileManager.default.createDirectory(at: layout.derivedThumbnailsDirectory, withIntermediateDirectories: true)
    try FileManager.default.createDirectory(at: layout.searchDirectory, withIntermediateDirectories: true)
    let marker = root.appendingPathComponent("marker.txt")
    let thumb = layout.derivedThumbnailsDirectory.appendingPathComponent("thumb.bin")
    let fts = layout.searchIndexDatabaseFile
    try Data("data".utf8).write(to: marker)
    try Data("thumb".utf8).write(to: thumb)
    try Data("fts".utf8).write(to: fts)

    let result = try await BYOKStorageBootstrap.resetWorkspace(
      environment: environment,
      backupPolicy: .deletePermanently
    )

    #expect(result.backupURL == nil)
    #expect(FileManager.default.fileExists(atPath: root.path))
    #expect(!FileManager.default.fileExists(atPath: marker.path))
    #expect(!FileManager.default.fileExists(atPath: thumb.path))
    #expect(!FileManager.default.fileExists(atPath: fts.path))
    let siblingRecovery = await BYOKStorageBootstrap.latestRecoveryBackup(environment: environment)
    #expect(siblingRecovery == nil)
  }

  @Test("Shared move-aside workspace reset preserves backup and prunes older copies")
  func resetWorkspaceMoveAsideAndPrune() async throws {
    let container = FileManager.default.temporaryDirectory
      .appendingPathComponent("byok-reset-move-\(UUID().uuidString)", isDirectory: true)
    defer { try? FileManager.default.removeItem(at: container) }

    let root = container.appendingPathComponent("BYOKchat", isDirectory: true)
    let telemetry = container.appendingPathComponent("Telemetry", isDirectory: true)
    let environment = BYOKStorageEnvironment(
      rootDirectory: root,
      userDefaultsSuiteName: "test.reset.move.\(UUID().uuidString)",
      credentialService: "test.reset.move.cred.\(UUID().uuidString)",
      mcpCredentialService: "test.reset.move.mcp.\(UUID().uuidString)",
      telemetryDirectory: telemetry
    )

    var lastResult: BYOKStorageResetResult?
    for index in 0..<4 {
      try FileManager.default.createDirectory(at: root, withIntermediateDirectories: true)
      let marker = root.appendingPathComponent("marker-\(index).txt")
      try Data("copy-\(index)".utf8).write(to: marker)
      lastResult = try await BYOKStorageBootstrap.resetWorkspace(
        environment: environment,
        backupPolicy: .moveAside(maxCopies: 2)
      )
    }

    let backupURL = try #require(lastResult?.backupURL)
    let recovered = try Data(contentsOf: backupURL.appendingPathComponent("marker-3.txt"))
    #expect(recovered == Data("copy-3".utf8))
    #expect(FileManager.default.fileExists(atPath: root.path))
    #expect(!FileManager.default.fileExists(atPath: root.appendingPathComponent("marker-3.txt").path))

    let backups = try FileManager.default.contentsOfDirectory(
      at: container,
      includingPropertiesForKeys: [.isDirectoryKey],
      options: [.skipsHiddenFiles]
    ).filter { $0.lastPathComponent.hasPrefix(BYOKStorageBootstrap.defaultRecoveryPrefix) }
    #expect(backups.count == 2)
  }
}
