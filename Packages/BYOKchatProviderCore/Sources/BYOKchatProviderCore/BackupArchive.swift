import Foundation
import ZIPFoundation

public enum BYOKBackupPlatform: String, Codable, Sendable, Equatable {
  case ios
  case macos
  case unknown

  public var displayName: String {
    switch self {
    case .ios: "iOS"
    case .macos: "macOS"
    case .unknown: "Unknown"
    }
  }
}

public struct BYOKBackupSourceMetadata: Sendable, Equatable {
  public var platform: BYOKBackupPlatform
  public var appVersion: String
  public var buildVersion: String

  public init(
    platform: BYOKBackupPlatform = .unknown,
    appVersion: String = "",
    buildVersion: String = ""
  ) {
    self.platform = platform
    self.appVersion = appVersion
    self.buildVersion = buildVersion
  }
}

public enum BYOKBackupCategory: String, CaseIterable, Identifiable, Codable, Sendable, Equatable {
  case providers
  case chats
  case attachments
  case projects
  case library
  case mcp
  case prompts
  case memory

  public var id: String { rawValue }

  public var title: String {
    switch self {
    case .providers: "Connections & Models"
    case .chats: "Chats"
    case .attachments: "Chat & Project Attachments"
    case .projects: "Projects"
    case .library: "Library"
    case .mcp: "MCP Servers"
    case .prompts: "Prompts"
    case .memory: "Memory"
    }
  }

  public var systemImage: String {
    switch self {
    case .providers: "key.horizontal"
    case .chats: "bubble.left.and.bubble.right"
    case .attachments: "paperclip"
    case .projects: "folder"
    case .library: "photo.on.rectangle.angled"
    case .mcp: "shippingbox"
    case .prompts: "text.bubble"
    case .memory: "brain"
    }
  }
}

public struct BYOKBackupAvailability: Codable, Sendable, Equatable {
  public var providerAccountCount: Int
  public var customProviderCount: Int
  public var conversationCount: Int
  public var chatAttachmentBlobCount: Int
  public var chatAttachmentBlobBytes: Int64
  public var projectCount: Int
  public var projectFileBlobCount: Int
  public var projectFileBlobBytes: Int64
  public var deduplicatedAttachmentBlobCount: Int
  public var deduplicatedAttachmentBlobBytes: Int64
  public var libraryEntryCount: Int
  public var libraryBlobBytes: Int64
  public var mcpServerCount: Int
  public var hasDefaultSystemPrompt: Bool
  public var globalPromptCount: Int
  public var memoryItemCount: Int
  public var estimatedMetadataBytes: Int64

  public init(
    providerAccountCount: Int = 0,
    customProviderCount: Int = 0,
    conversationCount: Int = 0,
    chatAttachmentBlobCount: Int = 0,
    chatAttachmentBlobBytes: Int64 = 0,
    projectCount: Int = 0,
    projectFileBlobCount: Int = 0,
    projectFileBlobBytes: Int64 = 0,
    deduplicatedAttachmentBlobCount: Int = 0,
    deduplicatedAttachmentBlobBytes: Int64 = 0,
    libraryEntryCount: Int = 0,
    libraryBlobBytes: Int64 = 0,
    mcpServerCount: Int = 0,
    hasDefaultSystemPrompt: Bool = false,
    globalPromptCount: Int = 0,
    memoryItemCount: Int = 0,
    estimatedMetadataBytes: Int64 = 0
  ) {
    self.providerAccountCount = providerAccountCount
    self.customProviderCount = customProviderCount
    self.conversationCount = conversationCount
    self.chatAttachmentBlobCount = chatAttachmentBlobCount
    self.chatAttachmentBlobBytes = chatAttachmentBlobBytes
    self.projectCount = projectCount
    self.projectFileBlobCount = projectFileBlobCount
    self.projectFileBlobBytes = projectFileBlobBytes
    self.deduplicatedAttachmentBlobCount = deduplicatedAttachmentBlobCount
    self.deduplicatedAttachmentBlobBytes = deduplicatedAttachmentBlobBytes
    self.libraryEntryCount = libraryEntryCount
    self.libraryBlobBytes = libraryBlobBytes
    self.mcpServerCount = mcpServerCount
    self.hasDefaultSystemPrompt = hasDefaultSystemPrompt
    self.globalPromptCount = globalPromptCount
    self.memoryItemCount = memoryItemCount
    self.estimatedMetadataBytes = estimatedMetadataBytes
  }

  private enum CodingKeys: String, CodingKey {
    case providerAccountCount
    case customProviderCount
    case conversationCount
    case chatAttachmentBlobCount
    case chatAttachmentBlobBytes
    case projectCount
    case projectFileBlobCount
    case projectFileBlobBytes
    case deduplicatedAttachmentBlobCount
    case deduplicatedAttachmentBlobBytes
    case libraryEntryCount
    case libraryBlobBytes
    case mcpServerCount
    case hasDefaultSystemPrompt
    case globalPromptCount
    case memoryItemCount
    case estimatedMetadataBytes
  }

  public init(from decoder: any Decoder) throws {
    let container = try decoder.container(keyedBy: CodingKeys.self)
    providerAccountCount = try container.decode(Int.self, forKey: .providerAccountCount)
    customProviderCount = try container.decode(Int.self, forKey: .customProviderCount)
    conversationCount = try container.decode(Int.self, forKey: .conversationCount)
    chatAttachmentBlobCount = try container.decode(Int.self, forKey: .chatAttachmentBlobCount)
    chatAttachmentBlobBytes = try container.decode(Int64.self, forKey: .chatAttachmentBlobBytes)
    projectCount = try container.decode(Int.self, forKey: .projectCount)
    projectFileBlobCount = try container.decode(Int.self, forKey: .projectFileBlobCount)
    projectFileBlobBytes = try container.decode(Int64.self, forKey: .projectFileBlobBytes)
    deduplicatedAttachmentBlobCount = try container.decode(
      Int.self,
      forKey: .deduplicatedAttachmentBlobCount
    )
    deduplicatedAttachmentBlobBytes = try container.decode(
      Int64.self,
      forKey: .deduplicatedAttachmentBlobBytes
    )
    libraryEntryCount = try container.decode(Int.self, forKey: .libraryEntryCount)
    libraryBlobBytes = try container.decode(Int64.self, forKey: .libraryBlobBytes)
    mcpServerCount = try container.decode(Int.self, forKey: .mcpServerCount)
    hasDefaultSystemPrompt = try container.decode(Bool.self, forKey: .hasDefaultSystemPrompt)
    globalPromptCount = try container.decode(Int.self, forKey: .globalPromptCount)
    memoryItemCount = try container.decodeIfPresent(Int.self, forKey: .memoryItemCount) ?? 0
    estimatedMetadataBytes = try container.decode(Int64.self, forKey: .estimatedMetadataBytes)
  }

  public func isAvailable(_ category: BYOKBackupCategory) -> Bool {
    switch category {
    case .providers:
      providerAccountCount > 0 || customProviderCount > 0
    case .chats:
      conversationCount > 0
    case .attachments:
      deduplicatedAttachmentBlobCount > 0
        || chatAttachmentBlobCount > 0
        || projectFileBlobCount > 0
    case .projects:
      projectCount > 0
    case .library:
      libraryEntryCount > 0
    case .mcp:
      mcpServerCount > 0
    case .prompts:
      hasDefaultSystemPrompt || globalPromptCount > 0
    case .memory:
      memoryItemCount > 0
    }
  }

  public var hasAnyData: Bool {
    BYOKBackupCategory.allCases.contains { $0 != .attachments && isAvailable($0) }
  }

  public func estimatedBytes(for selection: BYOKBackupSelection) -> Int64 {
    var total: Int64 = selection.hasAnySelected ? max(estimatedMetadataBytes, 2_048) : 0
    if selection.includeAttachments {
      if selection.includeChats && selection.includeProjects {
        total += deduplicatedAttachmentBlobBytes > 0
          ? deduplicatedAttachmentBlobBytes
          : (chatAttachmentBlobBytes + projectFileBlobBytes)
      } else if selection.includeChats {
        total += chatAttachmentBlobBytes
      } else if selection.includeProjects {
        total += projectFileBlobBytes
      }
    }
    if selection.includeLibrary {
      total += libraryBlobBytes
    }
    return total
  }

  public func detailSummary(
    for category: BYOKBackupCategory,
    selection: BYOKBackupSelection? = nil
  ) -> String {
    guard isAvailable(category) else { return "None" }
    switch category {
    case .providers:
      let count = providerAccountCount
      if count > 0 {
        return count == 1 ? "1 connection" : "\(count) connections"
      }
      return customProviderCount == 1 ? "1 custom provider" : "\(customProviderCount) custom providers"
    case .chats:
      return conversationCount == 1 ? "1 chat" : "\(conversationCount) chats"
    case .attachments:
      let includeChats = selection?.includeChats ?? true
      let includeProjects = selection?.includeProjects ?? true
      let count: Int
      let bytes: Int64
      if includeChats && includeProjects {
        count = deduplicatedAttachmentBlobCount > 0
          ? deduplicatedAttachmentBlobCount
          : (chatAttachmentBlobCount + projectFileBlobCount)
        bytes = deduplicatedAttachmentBlobBytes > 0
          ? deduplicatedAttachmentBlobBytes
          : (chatAttachmentBlobBytes + projectFileBlobBytes)
      } else if includeChats {
        count = chatAttachmentBlobCount
        bytes = chatAttachmentBlobBytes
      } else if includeProjects {
        count = projectFileBlobCount
        bytes = projectFileBlobBytes
      } else {
        return "Select Chats or Projects"
      }
      guard count > 0 else { return "None" }
      let fileLabel = count == 1 ? "1 file" : "\(count) files"
      let formatted = ByteCountFormatter.string(fromByteCount: max(0, bytes), countStyle: .file)
      return "\(fileLabel) · \(formatted)"
    case .projects:
      return projectCount == 1 ? "1 project" : "\(projectCount) projects"
    case .library:
      let label = libraryEntryCount == 1 ? "1 file" : "\(libraryEntryCount) files"
      let formatted = ByteCountFormatter.string(fromByteCount: max(0, libraryBlobBytes), countStyle: .file)
      return "\(label) · \(formatted)"
    case .mcp:
      return mcpServerCount == 1 ? "1 server" : "\(mcpServerCount) servers"
    case .prompts:
      switch (hasDefaultSystemPrompt, globalPromptCount) {
      case (true, let count) where count > 0:
        return "Default · \(count) saved"
      case (true, _):
        return "Default prompt"
      case (false, let count) where count > 0:
        return count == 1 ? "1 saved" : "\(count) saved"
      default:
        return "None"
      }
    case .memory:
      return memoryItemCount == 1 ? "1 memory" : "\(memoryItemCount) memories"
    }
  }
}

public struct BYOKBackupSelection: Sendable, Equatable {
  public var includeProviders: Bool
  public var includeChats: Bool
  public var includeAttachments: Bool
  public var includeProjects: Bool
  public var includeLibrary: Bool
  public var includeMCP: Bool
  public var includePrompts: Bool
  public var includeMemory: Bool

  public init(
    includeProviders: Bool = true,
    includeChats: Bool = true,
    includeAttachments: Bool = true,
    includeProjects: Bool = true,
    includeLibrary: Bool = true,
    includeMCP: Bool = true,
    includePrompts: Bool = true,
    includeMemory: Bool = true
  ) {
    self.includeProviders = includeProviders
    self.includeChats = includeChats
    self.includeAttachments = includeAttachments
    self.includeProjects = includeProjects
    self.includeLibrary = includeLibrary
    self.includeMCP = includeMCP
    self.includePrompts = includePrompts
    self.includeMemory = includeMemory
  }

  public static func allAvailable(for availability: BYOKBackupAvailability) -> BYOKBackupSelection {
    var selection = BYOKBackupSelection(
      includeProviders: availability.isAvailable(.providers),
      includeChats: availability.isAvailable(.chats),
      includeAttachments: availability.isAvailable(.attachments),
      includeProjects: availability.isAvailable(.projects),
      includeLibrary: availability.isAvailable(.library),
      includeMCP: availability.isAvailable(.mcp),
      includePrompts: availability.isAvailable(.prompts),
      includeMemory: availability.isAvailable(.memory)
    )
    selection.normalize(for: availability, requireProvidersForChats: true)
    return selection
  }

  public var hasAnySelected: Bool {
    includeProviders
      || includeChats
      || includeProjects
      || includeLibrary
      || includeMCP
      || includePrompts
      || includeMemory
  }

  public func isSelected(_ category: BYOKBackupCategory) -> Bool {
    switch category {
    case .providers: includeProviders
    case .chats: includeChats
    case .attachments: includeAttachments
    case .projects: includeProjects
    case .library: includeLibrary
    case .mcp: includeMCP
    case .prompts: includePrompts
    case .memory: includeMemory
    }
  }

  public mutating func setSelected(
    _ value: Bool,
    for category: BYOKBackupCategory,
    availability: BYOKBackupAvailability,
    requireProvidersForChats: Bool
  ) {
    switch category {
    case .providers: includeProviders = value
    case .chats: includeChats = value
    case .attachments: includeAttachments = value
    case .projects: includeProjects = value
    case .library: includeLibrary = value
    case .mcp: includeMCP = value
    case .prompts: includePrompts = value
    case .memory: includeMemory = value
    }
    normalize(for: availability, requireProvidersForChats: requireProvidersForChats)
  }

  public mutating func normalize(
    for availability: BYOKBackupAvailability,
    requireProvidersForChats: Bool
  ) {
    if !availability.isAvailable(.providers) { includeProviders = false }
    if !availability.isAvailable(.chats) { includeChats = false }
    if !availability.isAvailable(.projects) { includeProjects = false }
    if !availability.isAvailable(.library) { includeLibrary = false }
    if !availability.isAvailable(.mcp) { includeMCP = false }
    if !availability.isAvailable(.prompts) { includePrompts = false }
    if !availability.isAvailable(.memory) { includeMemory = false }

    if requireProvidersForChats, includeChats, availability.isAvailable(.providers) {
      includeProviders = true
    }

    let attachmentSourceSelected =
      (includeChats && availability.chatAttachmentBlobCount > 0)
      || (includeProjects && availability.projectFileBlobCount > 0)
    if !availability.isAvailable(.attachments) || !attachmentSourceSelected {
      includeAttachments = false
    }
  }

  public func isToggleDisabled(
    _ category: BYOKBackupCategory,
    availability: BYOKBackupAvailability,
    requireProvidersForChats: Bool
  ) -> Bool {
    guard availability.isAvailable(category) else { return true }
    switch category {
    case .providers:
      return requireProvidersForChats && includeChats
    case .attachments:
      let hasSelectedOwner =
        (includeChats && availability.chatAttachmentBlobCount > 0)
        || (includeProjects && availability.projectFileBlobCount > 0)
      return !hasSelectedOwner
    case .chats, .projects, .library, .mcp, .prompts, .memory:
      return false
    }
  }
}

public struct BYOKBackupExportPreview: Sendable, Equatable {
  public var availability: BYOKBackupAvailability

  public init(availability: BYOKBackupAvailability) {
    self.availability = availability
  }
}

public struct BYOKBackupManifest: Codable, Sendable, Equatable {
  public static let currentFormatVersion = 1

  public var formatVersion: Int
  public var exportedAt: Date
  public var sourcePlatform: BYOKBackupPlatform
  public var appVersion: String
  public var buildVersion: String
  public var includesAttachments: Bool
  public var availability: BYOKBackupAvailability
  public var blobCount: Int
  public var totalBlobBytes: Int64
  public var conversationAccountIDs: [ProviderAccountID]?
  public var providerAccountIDs: [ProviderAccountID]?
  public var archiveFileBytes: Int64?

  public init(
    formatVersion: Int = Self.currentFormatVersion,
    exportedAt: Date = .now,
    sourcePlatform: BYOKBackupPlatform = .unknown,
    appVersion: String = "",
    buildVersion: String = "",
    includesAttachments: Bool,
    availability: BYOKBackupAvailability,
    blobCount: Int,
    totalBlobBytes: Int64,
    conversationAccountIDs: [ProviderAccountID]? = nil,
    providerAccountIDs: [ProviderAccountID]? = nil,
    archiveFileBytes: Int64? = nil
  ) {
    self.formatVersion = formatVersion
    self.exportedAt = exportedAt
    self.sourcePlatform = sourcePlatform
    self.appVersion = appVersion
    self.buildVersion = buildVersion
    self.includesAttachments = includesAttachments
    self.availability = availability
    self.blobCount = blobCount
    self.totalBlobBytes = totalBlobBytes
    self.conversationAccountIDs = conversationAccountIDs
    self.providerAccountIDs = providerAccountIDs
    self.archiveFileBytes = archiveFileBytes
  }
}

public struct BYOKBackupProgress: Sendable, Equatable {
  public enum Stage: String, Sendable, Equatable {
    case preparing
    case packagingMetadata
    case packagingFiles
    case validating
    case restoringFiles
    case restoringWorkspaces
    case finalizing
  }

  public var stage: Stage
  public var message: String
  public var completedUnits: Int
  public var totalUnits: Int

  public init(stage: Stage, message: String, completedUnits: Int, totalUnits: Int) {
    self.stage = stage
    self.message = message
    self.completedUnits = completedUnits
    self.totalUnits = totalUnits
  }

  public var fractionCompleted: Double {
    guard totalUnits > 0 else { return 0 }
    return min(max(Double(completedUnits) / Double(totalUnits), 0), 1)
  }
}

public struct BYOKBackupBlobRecord: Codable, Sendable, Equatable {
  public var id: String
  public var filename: String
  public var mimeType: String
  public var byteCount: Int
  public var createdAt: Date

  public init(
    id: String,
    filename: String,
    mimeType: String,
    byteCount: Int,
    createdAt: Date
  ) {
    self.id = id
    self.filename = filename
    self.mimeType = mimeType
    self.byteCount = byteCount
    self.createdAt = createdAt
  }
}

struct BYOKBackupArchiveWorkspace: Codable, Sendable, Equatable {
  static let currentSchemaVersion = 1

  var schemaVersion: Int
  var providerWorkspace: ProviderWorkspaceState?
  var conversationWorkspace: ConversationWorkspaceState?
  var mcpWorkspace: MCPWorkspaceState?
  var projectWorkspace: ProjectWorkspaceState?
  var libraryEntries: [LibraryEntry]?
  var preferences: BYOKchatBackupPreferences?
  var memoryWorkspace: MemoryWorkspaceState?
  var blobRecords: [BYOKBackupBlobRecord]?

  init(
    schemaVersion: Int = Self.currentSchemaVersion,
    providerWorkspace: ProviderWorkspaceState? = nil,
    conversationWorkspace: ConversationWorkspaceState? = nil,
    mcpWorkspace: MCPWorkspaceState? = nil,
    projectWorkspace: ProjectWorkspaceState? = nil,
    libraryEntries: [LibraryEntry]? = nil,
    preferences: BYOKchatBackupPreferences? = nil,
    memoryWorkspace: MemoryWorkspaceState? = nil,
    blobRecords: [BYOKBackupBlobRecord]? = nil
  ) {
    self.schemaVersion = schemaVersion
    self.providerWorkspace = providerWorkspace
    self.conversationWorkspace = conversationWorkspace
    self.mcpWorkspace = mcpWorkspace
    self.projectWorkspace = projectWorkspace
    self.libraryEntries = libraryEntries
    self.preferences = preferences
    self.memoryWorkspace = memoryWorkspace
    self.blobRecords = blobRecords
  }
}

struct BYOKExtractedBackupArchive: Sendable {
  let manifest: BYOKBackupManifest
  let workspace: BYOKBackupArchiveWorkspace
  let extractedBlobURLs: [String: URL]
  let skippedBlobIDs: Set<String>
  let failedCategories: Set<BYOKBackupCategory>
  let decodeWarnings: [String]
  let tempDirectoryURL: URL
}

enum BYOKBackupArchiveIO {
  static let manifestEntryPath = "manifest.json"
  static let workspaceEntryPath = "workspace.json"
  static let blobsPrefix = "blobs/"

  static let maxManifestBytes = 2 * 1_024 * 1_024
  static let maxWorkspaceBytes = 256 * 1_024 * 1_024
  static let maxBlobBytes = 20 * 1_024 * 1_024

  static func readManifest(at sourceURL: URL) async throws -> BYOKBackupManifest {
    try await Task.detached(priority: .userInitiated) {
      #if canImport(Darwin)
        let accessed = sourceURL.startAccessingSecurityScopedResource()
        defer { if accessed { sourceURL.stopAccessingSecurityScopedResource() } }
      #endif

      let archive = try openReadableArchive(at: sourceURL)
      try validateArchiveEntries(archive)

      guard let manifestEntry = archive[manifestEntryPath] else {
        throw ProviderError.invalidRequest("This file is not a valid BYOK Chat backup.")
      }
      let manifestData = try extractBoundedData(
        from: archive,
        entry: manifestEntry,
        maxBytes: maxManifestBytes
      )
      var manifest = try JSONDecoder.provider.decode(BYOKBackupManifest.self, from: manifestData)
      guard manifest.formatVersion == BYOKBackupManifest.currentFormatVersion else {
        throw ProviderError.backupVersionUnsupported(manifest.formatVersion)
      }
      if let attributes = try? FileManager.default.attributesOfItem(atPath: sourceURL.path),
        let size = attributes[.size] as? NSNumber
      {
        manifest.archiveFileBytes = size.int64Value
      }
      return manifest
    }.value
  }

  static func writeArchive(
    to destinationURL: URL,
    manifest: BYOKBackupManifest,
    workspace: BYOKBackupArchiveWorkspace,
    blobRecords: [BYOKBackupBlobRecord],
    blobStore: any AttachmentBlobStoring,
    onProgress: (@Sendable (BYOKBackupProgress) -> Void)? = nil
  ) async throws {
    let fileManager = FileManager.default
    let stagingDir = fileManager.temporaryDirectory
      .appendingPathComponent("byok-backup-export-\(UUID().uuidString)", isDirectory: true)
    let blobsDir = stagingDir.appendingPathComponent("blobs", isDirectory: true)
    try fileManager.createDirectory(at: blobsDir, withIntermediateDirectories: true)
    defer { try? fileManager.removeItem(at: stagingDir) }

    let totalUnits = max(1, blobRecords.count + 2)
    onProgress?(
      BYOKBackupProgress(
        stage: .packagingMetadata,
        message: "Packaging workspace data…",
        completedUnits: 0,
        totalUnits: totalUnits
      )
    )

    let workspaceData = try JSONEncoder.providerEncoderWithoutAttachmentData.encode(workspace)
    let workspaceFileURL = stagingDir.appendingPathComponent(workspaceEntryPath, isDirectory: false)
    try workspaceData.write(to: workspaceFileURL, options: .atomic)

    var stagedBlobs: [(record: BYOKBackupBlobRecord, fileURL: URL)] = []
    stagedBlobs.reserveCapacity(blobRecords.count)

    for (index, record) in blobRecords.enumerated() {
      guard isValidBlobID(record.id) else { continue }
      guard let data = try? await blobStore.loadData(record.id),
        !data.isEmpty,
        data.count <= maxBlobBytes
      else { continue }

      let stagedFileURL = blobsDir.appendingPathComponent(record.id, isDirectory: false)
      try data.write(to: stagedFileURL, options: .atomic)
      stagedBlobs.append((record, stagedFileURL))

      onProgress?(
        BYOKBackupProgress(
          stage: .packagingFiles,
          message: "Packaging files (\(index + 1) of \(blobRecords.count))…",
          completedUnits: index + 1,
          totalUnits: totalUnits
        )
      )
    }

    var finalManifest = manifest
    finalManifest.blobCount = stagedBlobs.count
    finalManifest.totalBlobBytes = stagedBlobs.reduce(0) { $0 + Int64($1.record.byteCount) }
    finalManifest.archiveFileBytes = nil
    let manifestData = try JSONEncoder.providerEncoder.encode(finalManifest)
    let manifestFileURL = stagingDir.appendingPathComponent(manifestEntryPath, isDirectory: false)
    try manifestData.write(to: manifestFileURL, options: .atomic)

    let stagedArchiveURL = stagingDir.appendingPathComponent("archive.byokchat", isDirectory: false)
    let entriesToZip = stagedBlobs.map(\.record)
    try await Task.detached(priority: .userInitiated) {
      let archive = try Archive(url: stagedArchiveURL, accessMode: .create)
      try archive.addEntry(
        with: manifestEntryPath,
        relativeTo: stagingDir,
        compressionMethod: .deflate
      )
      try archive.addEntry(
        with: workspaceEntryPath,
        relativeTo: stagingDir,
        compressionMethod: .deflate
      )
      for record in entriesToZip {
        let method: CompressionMethod = shouldCompressBlob(
          mimeType: record.mimeType,
          filename: record.filename
        ) ? .deflate : .none
        try archive.addEntry(
          with: "\(blobsPrefix)\(record.id)",
          relativeTo: stagingDir,
          compressionMethod: method
        )
      }
    }.value

    onProgress?(
      BYOKBackupProgress(
        stage: .finalizing,
        message: "Finalizing backup archive…",
        completedUnits: totalUnits - 1,
        totalUnits: totalUnits
      )
    )

    try await Task.detached(priority: .userInitiated) {
      try copyStagedArchive(from: stagedArchiveURL, to: destinationURL)
    }.value

    onProgress?(
      BYOKBackupProgress(
        stage: .finalizing,
        message: "Backup ready.",
        completedUnits: totalUnits,
        totalUnits: totalUnits
      )
    )
  }

  private static func copyStagedArchive(from sourceURL: URL, to destinationURL: URL) throws {
    #if canImport(Darwin)
      let accessed = destinationURL.startAccessingSecurityScopedResource()
      defer { if accessed { destinationURL.stopAccessingSecurityScopedResource() } }
    #endif

    let fileManager = FileManager.default
    let parentDir = destinationURL.deletingLastPathComponent()
    if !fileManager.fileExists(atPath: parentDir.path) {
      try fileManager.createDirectory(at: parentDir, withIntermediateDirectories: true)
    }

    // Stream-copy directly into `destinationURL` so macOS App Sandbox NSSavePanel
    // destinations and cross-volume targets (e.g. external drives, iCloud Drive)
    // succeed without creating sibling temp files or loading the archive into RAM.
    if !fileManager.fileExists(atPath: destinationURL.path) {
      guard fileManager.createFile(atPath: destinationURL.path, contents: nil) else {
        throw ProviderError.invalidRequest("Could not create backup file at the selected destination.")
      }
    }
    let reader = try FileHandle(forReadingFrom: sourceURL)
    defer { try? reader.close() }
    let writer = try FileHandle(forWritingTo: destinationURL)
    defer { try? writer.close() }
    try writer.truncate(atOffset: 0)
    let chunkSize = 262_144
    while true {
      let chunk = try reader.read(upToCount: chunkSize) ?? Data()
      if chunk.isEmpty { break }
      try writer.write(contentsOf: chunk)
    }
    try writer.synchronize()
  }

  static func extractArchiveForImport(
    at sourceURL: URL,
    selection: BYOKBackupSelection?,
    onProgress: (@Sendable (BYOKBackupProgress) -> Void)? = nil
  ) async throws -> BYOKExtractedBackupArchive {
    try await Task.detached(priority: .userInitiated) {
      #if canImport(Darwin)
        let accessed = sourceURL.startAccessingSecurityScopedResource()
        defer { if accessed { sourceURL.stopAccessingSecurityScopedResource() } }
      #endif

      onProgress?(
        BYOKBackupProgress(
          stage: .validating,
          message: "Validating backup archive…",
          completedUnits: 0,
          totalUnits: 1
        )
      )

      let archive = try openReadableArchive(at: sourceURL)
      try validateArchiveEntries(archive)

      guard let manifestEntry = archive[manifestEntryPath],
        let workspaceEntry = archive[workspaceEntryPath]
      else {
        throw ProviderError.invalidRequest("This file is not a valid BYOK Chat backup.")
      }

      let manifestData = try extractBoundedData(
        from: archive,
        entry: manifestEntry,
        maxBytes: maxManifestBytes
      )
      var manifest = try JSONDecoder.provider.decode(BYOKBackupManifest.self, from: manifestData)
      guard manifest.formatVersion == BYOKBackupManifest.currentFormatVersion else {
        throw ProviderError.backupVersionUnsupported(manifest.formatVersion)
      }
      if let attributes = try? FileManager.default.attributesOfItem(atPath: sourceURL.path),
        let size = attributes[.size] as? NSNumber
      {
        manifest.archiveFileBytes = size.int64Value
      }

      let effectiveSelection = selection ?? .allAvailable(for: manifest.availability)

      let workspaceData = try extractBoundedData(
        from: archive,
        entry: workspaceEntry,
        maxBytes: maxWorkspaceBytes
      )
      let decoded = try decodeWorkspaceSectionIsolated(
        from: workspaceData,
        selection: effectiveSelection
      )
      let workspace = decoded.workspace

      let neededBlobIDs = requiredBlobIDs(in: workspace, selection: effectiveSelection)

      let fileManager = FileManager.default
      let tempDir = fileManager.temporaryDirectory
        .appendingPathComponent("byok-backup-import-\(UUID().uuidString)", isDirectory: true)
      try fileManager.createDirectory(at: tempDir, withIntermediateDirectories: true)

      do {
        var extractedURLs: [String: URL] = [:]
        var skippedBlobIDs: Set<String> = []
        let sortedBlobIDs = neededBlobIDs.sorted()
        let totalUnits = max(1, sortedBlobIDs.count + 2)
        for (index, blobID) in sortedBlobIDs.enumerated() {
          guard isValidBlobID(blobID) else {
            skippedBlobIDs.insert(blobID)
            continue
          }
          guard let entry = archive["\(blobsPrefix)\(blobID)"] else {
            continue
          }
          guard entry.type == .file,
            entry.uncompressedSize > 0,
            entry.uncompressedSize <= UInt64(maxBlobBytes)
          else {
            skippedBlobIDs.insert(blobID)
            continue
          }
          let targetURL = tempDir.appendingPathComponent(blobID, isDirectory: false)
          do {
            _ = try archive.extract(entry, to: targetURL)
            let attrs = try fileManager.attributesOfItem(atPath: targetURL.path)
            let actualSize = (attrs[.size] as? NSNumber)?.intValue ?? 0
            guard actualSize > 0, actualSize <= maxBlobBytes else {
              try? fileManager.removeItem(at: targetURL)
              skippedBlobIDs.insert(blobID)
              continue
            }
            extractedURLs[blobID] = targetURL
          } catch {
            try? fileManager.removeItem(at: targetURL)
            skippedBlobIDs.insert(blobID)
          }
          onProgress?(
            BYOKBackupProgress(
              stage: .restoringFiles,
              message: "Extracting files (\(index + 1) of \(sortedBlobIDs.count))…",
              completedUnits: index + 1,
              totalUnits: totalUnits
            )
          )
        }

        return BYOKExtractedBackupArchive(
          manifest: manifest,
          workspace: workspace,
          extractedBlobURLs: extractedURLs,
          skippedBlobIDs: skippedBlobIDs,
          failedCategories: decoded.failedCategories,
          decodeWarnings: decoded.warnings,
          tempDirectoryURL: tempDir
        )
      } catch {
        try? fileManager.removeItem(at: tempDir)
        throw error
      }
    }.value
  }

  private static func decodeWorkspaceSectionIsolated(
    from workspaceData: Data,
    selection: BYOKBackupSelection
  ) throws -> (
    workspace: BYOKBackupArchiveWorkspace,
    failedCategories: Set<BYOKBackupCategory>,
    warnings: [String]
  ) {
    let rawObject: Any
    do {
      rawObject = try JSONSerialization.jsonObject(with: workspaceData, options: [])
    } catch {
      throw ProviderError.invalidRequest("Backup workspace metadata is corrupted and could not be read.")
    }
    guard let root = rawObject as? [String: Any] else {
      throw ProviderError.invalidRequest("Backup workspace metadata is not a valid JSON object.")
    }
    guard let rawSchema = root["schemaVersion"] as? NSNumber,
      CFGetTypeID(rawSchema) != CFBooleanGetTypeID(),
      let schemaVersion = Int(exactly: rawSchema)
    else {
      throw ProviderError.invalidRequest("Backup workspace metadata is missing its schema version.")
    }
    guard schemaVersion == BYOKBackupArchiveWorkspace.currentSchemaVersion else {
      throw ProviderError.backupVersionUnsupported(schemaVersion)
    }

    var workspace = BYOKBackupArchiveWorkspace(schemaVersion: schemaVersion)
    var failedCategories: Set<BYOKBackupCategory> = []
    var warnings: [String] = []
    var decodedSelectedCount = 0

    func decodeSection<T: Decodable>(
      key: String,
      as type: T.Type,
      category: BYOKBackupCategory,
      label: String
    ) -> T? {
      guard let rawValue = root[key], !(rawValue is NSNull) else {
        return nil
      }
      do {
        guard JSONSerialization.isValidJSONObject(rawValue) else {
          throw ProviderError.invalidRequest("Invalid \(label) section.")
        }
        let sectionData = try JSONSerialization.data(withJSONObject: rawValue, options: [])
        let decoded = try JSONDecoder.provider.decode(type, from: sectionData)
        decodedSelectedCount += 1
        return decoded
      } catch {
        failedCategories.insert(category)
        warnings.append("\(label) could not be read from this backup and were skipped.")
        return nil
      }
    }

    if selection.includeProviders {
      workspace.providerWorkspace = decodeSection(
        key: "providerWorkspace",
        as: ProviderWorkspaceState.self,
        category: .providers,
        label: "Connections & Models"
      )
    }
    if selection.includeChats {
      workspace.conversationWorkspace = decodeSection(
        key: "conversationWorkspace",
        as: ConversationWorkspaceState.self,
        category: .chats,
        label: "Chats"
      )
    }
    if selection.includeMCP {
      workspace.mcpWorkspace = decodeSection(
        key: "mcpWorkspace",
        as: MCPWorkspaceState.self,
        category: .mcp,
        label: "MCP Servers"
      )
    }
    if selection.includeProjects {
      workspace.projectWorkspace = decodeSection(
        key: "projectWorkspace",
        as: ProjectWorkspaceState.self,
        category: .projects,
        label: "Projects"
      )
    }
    if selection.includeLibrary {
      workspace.libraryEntries = decodeSection(
        key: "libraryEntries",
        as: [LibraryEntry].self,
        category: .library,
        label: "Library files"
      )
    }
    if selection.includePrompts {
      workspace.preferences = decodeSection(
        key: "preferences",
        as: BYOKchatBackupPreferences.self,
        category: .prompts,
        label: "Prompts"
      )
    }
    if selection.includeMemory {
      workspace.memoryWorkspace = decodeSection(
        key: "memoryWorkspace",
        as: MemoryWorkspaceState.self,
        category: .memory,
        label: "Memory"
      )
    }
    if selection.includeAttachments || selection.includeLibrary {
      if let rawBlobRecords = root["blobRecords"], !(rawBlobRecords is NSNull) {
        if JSONSerialization.isValidJSONObject(rawBlobRecords),
          let sectionData = try? JSONSerialization.data(withJSONObject: rawBlobRecords, options: []),
          let decoded = try? JSONDecoder.provider.decode([BYOKBackupBlobRecord].self, from: sectionData)
        {
          workspace.blobRecords = decoded
        } else {
          warnings.append("File metadata could not be read; restored files will use fallback names.")
        }
      }
    }

    if !failedCategories.isEmpty && decodedSelectedCount == 0 {
      throw ProviderError.invalidRequest(
        "None of the selected sections could be decoded from this backup."
      )
    }

    return (workspace, failedCategories, warnings)
  }

  private static func openReadableArchive(at url: URL) throws -> Archive {
    do {
      return try Archive(url: url, accessMode: .read)
    } catch {
      throw ProviderError.invalidRequest("Could not open this backup file. Make sure it is a valid .byokchat archive.")
    }
  }

  private static func validateArchiveEntries(_ archive: Archive) throws {
    var seenPaths: Set<String> = []
    for entry in archive {
      let path = entry.path
      guard !path.isEmpty,
        !path.hasPrefix("/"),
        !path.contains("\\"),
        !path.contains("\0")
      else {
        throw ProviderError.invalidRequest("Backup archive contains an unsafe path.")
      }
      let components = path.split(separator: "/")
      guard !components.contains(".."), !components.contains(".") else {
        throw ProviderError.invalidRequest("Backup archive contains an unsafe path.")
      }
      guard entry.type != .symlink else {
        throw ProviderError.invalidRequest("Backup archive cannot contain symbolic links.")
      }
      guard seenPaths.insert(path).inserted else {
        throw ProviderError.invalidRequest("Backup archive contains duplicate entry \(path).")
      }
    }
  }

  private static func extractBoundedData(
    from archive: Archive,
    entry: Entry,
    maxBytes: Int
  ) throws -> Data {
    guard entry.type == .file else {
      throw ProviderError.invalidRequest("Backup archive contains an invalid entry: \(entry.path)")
    }
    guard entry.uncompressedSize <= UInt64(maxBytes) else {
      throw ProviderError.invalidRequest("Backup entry \(entry.path) exceeds the maximum allowed size.")
    }
    var buffer = Data()
    buffer.reserveCapacity(min(Int(entry.uncompressedSize), 1_048_576))
    _ = try archive.extract(entry) { chunk in
      guard buffer.count + chunk.count <= maxBytes else {
        throw ProviderError.invalidRequest("Backup entry \(entry.path) exceeds the maximum allowed size.")
      }
      buffer.append(chunk)
    }
    return buffer
  }

  private static func requiredBlobIDs(
    in workspace: BYOKBackupArchiveWorkspace,
    selection: BYOKBackupSelection
  ) -> Set<String> {
    var ids: Set<String> = []
    if selection.includeChats && selection.includeAttachments,
      let conversations = workspace.conversationWorkspace?.conversations
    {
      for conversation in conversations {
        for message in conversation.messages {
          for attachment in message.attachments ?? [] {
            ids.insert(attachment.id)
          }
        }
      }
    }
    if selection.includeProjects && selection.includeAttachments,
      let projects = workspace.projectWorkspace?.projects
    {
      for project in projects {
        for file in project.projectFiles {
          ids.insert(file.id)
        }
      }
    }
    if selection.includeLibrary, let entries = workspace.libraryEntries {
      for entry in entries {
        ids.insert(entry.id.rawValue)
      }
    }
    return ids
  }

  private static func isValidBlobID(_ id: String) -> Bool {
    !id.isEmpty
      && !id.contains("/")
      && !id.contains("\\")
      && !id.contains("\0")
      && id != "."
      && id != ".."
  }

  private static func shouldCompressBlob(mimeType: String, filename: String) -> Bool {
    let lowerMime = mimeType.lowercased()
    if lowerMime.hasPrefix("text/")
      || lowerMime == "application/json"
      || lowerMime == "application/xml"
      || lowerMime == "application/javascript"
      || lowerMime == "application/yaml"
      || lowerMime == "application/x-yaml"
      || lowerMime == "image/svg+xml"
    {
      return true
    }
    let ext = (filename as NSString).pathExtension.lowercased()
    return ["txt", "md", "json", "csv", "xml", "html", "css", "js", "ts", "swift", "py", "yaml", "yml", "svg", "log"].contains(ext)
  }

  static func writeRawArchive(
    to destinationURL: URL,
    manifestData: Data,
    workspaceData: Data,
    blobs: [String: Data] = [:]
  ) throws {
    let fileManager = FileManager.default
    let stagingDir = fileManager.temporaryDirectory
      .appendingPathComponent("byok-raw-archive-\(UUID().uuidString)", isDirectory: true)
    let blobsDir = stagingDir.appendingPathComponent("blobs", isDirectory: true)
    try fileManager.createDirectory(at: blobsDir, withIntermediateDirectories: true)
    defer { try? fileManager.removeItem(at: stagingDir) }

    try manifestData.write(
      to: stagingDir.appendingPathComponent(manifestEntryPath, isDirectory: false),
      options: .atomic
    )
    try workspaceData.write(
      to: stagingDir.appendingPathComponent(workspaceEntryPath, isDirectory: false),
      options: .atomic
    )
    for (blobID, data) in blobs {
      try data.write(
        to: blobsDir.appendingPathComponent(blobID, isDirectory: false),
        options: .atomic
      )
    }

    let stagedArchiveURL = stagingDir.appendingPathComponent("archive.byokchat", isDirectory: false)
    let archive = try Archive(url: stagedArchiveURL, accessMode: .create)
    try archive.addEntry(with: manifestEntryPath, relativeTo: stagingDir, compressionMethod: .deflate)
    try archive.addEntry(with: workspaceEntryPath, relativeTo: stagingDir, compressionMethod: .deflate)
    for blobID in blobs.keys.sorted() {
      try archive.addEntry(
        with: "\(blobsPrefix)\(blobID)",
        relativeTo: stagingDir,
        compressionMethod: .none
      )
    }
    try copyStagedArchive(from: stagedArchiveURL, to: destinationURL)
  }
}
