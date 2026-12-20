import Foundation

public enum MemoryItemSource: String, Codable, Sendable, Equatable {
  case user
  case assistant
}

public struct MemoryItem: Codable, Sendable, Equatable, Identifiable {
  public var id: String
  public var content: String
  public var source: MemoryItemSource
  public var createdAt: Date
  public var updatedAt: Date

  public init(
    id: String,
    content: String,
    source: MemoryItemSource = .user,
    createdAt: Date = .now,
    updatedAt: Date = .now
  ) {
    self.id = id
    self.content = content
    self.source = source
    self.createdAt = createdAt
    self.updatedAt = updatedAt
  }
}

public struct MemorySettings: Codable, Sendable, Equatable {
  /// Free tier: user-controlled Saved Memories toggle (default OFF on fresh installs).
  public var savedMemoriesEnabled: Bool
  /// Pro tier (gated by `chatSearch` / full-text search entitlement): opt-in past-chat recall.
  public var referencePastChatsEnabled: Bool

  public init(
    savedMemoriesEnabled: Bool = false,
    referencePastChatsEnabled: Bool = false
  ) {
    self.savedMemoriesEnabled = savedMemoriesEnabled
    self.referencePastChatsEnabled = referencePastChatsEnabled
  }
}

public struct MemoryWorkspaceState: Codable, Sendable, Equatable {
  public static let currentSchemaVersion = 1

  public var schemaVersion: Int
  public var settings: MemorySettings
  public var items: [MemoryItem]

  public init(
    schemaVersion: Int = Self.currentSchemaVersion,
    settings: MemorySettings = MemorySettings(),
    items: [MemoryItem] = []
  ) {
    self.schemaVersion = schemaVersion
    self.settings = settings
    self.items = items
  }
}

public protocol MemoryWorkspacePersistence: Sendable {
  func load() async throws -> MemoryWorkspaceState?
  func save(_ state: MemoryWorkspaceState) async throws
}

public actor InMemoryMemoryWorkspacePersistence: MemoryWorkspacePersistence {
  private var state: MemoryWorkspaceState?

  public init(initialState: MemoryWorkspaceState? = nil) {
    self.state = initialState
  }

  public func load() async throws -> MemoryWorkspaceState? {
    state
  }

  public func save(_ state: MemoryWorkspaceState) async throws {
    self.state = state
  }
}

public struct JSONFileMemoryWorkspacePersistence: MemoryWorkspacePersistence {
  public let fileURL: URL

  public init(fileURL: URL) {
    self.fileURL = fileURL
  }

  public func load() async throws -> MemoryWorkspaceState? {
    guard FileManager.default.fileExists(atPath: fileURL.path) else {
      return nil
    }
    let data = try Data(contentsOf: fileURL)
    let state = try JSONDecoder.provider.decode(MemoryWorkspaceState.self, from: data)
    guard state.schemaVersion == MemoryWorkspaceState.currentSchemaVersion else {
      throw ProviderError.workspaceVersionUnsupported(state.schemaVersion)
    }
    return state
  }

  public func save(_ state: MemoryWorkspaceState) async throws {
    let directory = fileURL.deletingLastPathComponent()
    try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
    let data = try JSONEncoder.providerEncoder.encode(state)
    try data.write(to: fileURL, options: [.atomic])
  }
}

public enum MemorySaveOutcome: Sendable, Equatable {
  case saved(MemoryItem)
  case alreadyExists(MemoryItem)

  public var item: MemoryItem {
    switch self {
    case .saved(let item), .alreadyExists(let item):
      item
    }
  }
}

public enum MemoryStoreError: LocalizedError, Sendable, Equatable {
  case emptyContent
  case limitReached(maxItems: Int)
  case itemNotFound(String)

  public var errorDescription: String? {
    switch self {
    case .emptyContent:
      return "Memory content cannot be empty."
    case .limitReached(let maxItems):
      return "Memory limit reached (\(maxItems) items). Delete an existing memory before saving a new one."
    case .itemNotFound(let id):
      return "Memory item '\(id)' was not found."
    }
  }
}

/// Persistent local store for Unified Memory (Saved Memories + Reference Past Chats preference).
public actor MemoryStore {
  public static let maxItems = 100
  public static let maxItemLength = 200

  private let persistence: any MemoryWorkspacePersistence
  private var state: MemoryWorkspaceState

  public init(
    persistence: any MemoryWorkspacePersistence = InMemoryMemoryWorkspacePersistence()
  ) {
    self.persistence = persistence
    self.state = MemoryWorkspaceState()
  }

  public func load() async throws {
    if let loaded = try await persistence.load() {
      state = Self.sanitizedState(loaded)
    } else {
      state = MemoryWorkspaceState()
    }
  }

  public func snapshot() -> MemoryWorkspaceState {
    state
  }

  public func settings() -> MemorySettings {
    state.settings
  }

  public func items() -> [MemoryItem] {
    state.items
  }

  public func setSavedMemoriesEnabled(_ enabled: Bool) async throws {
    guard state.settings.savedMemoriesEnabled != enabled else { return }
    var next = state
    next.settings.savedMemoriesEnabled = enabled
    try await persistence.save(next)
    state = next
  }

  public func setReferencePastChatsEnabled(_ enabled: Bool) async throws {
    guard state.settings.referencePastChatsEnabled != enabled else { return }
    var next = state
    next.settings.referencePastChatsEnabled = enabled
    try await persistence.save(next)
    state = next
  }

  @discardableResult
  public func saveItem(
    content rawContent: String,
    source: MemoryItemSource = .user,
    now: Date = .now
  ) async throws -> MemorySaveOutcome {
    let normalized = Self.normalizeContent(rawContent)
    guard !normalized.isEmpty else {
      throw MemoryStoreError.emptyContent
    }

    let lookupKey = normalized.lowercased()
    if let existing = state.items.first(where: { $0.content.lowercased() == lookupKey }) {
      return .alreadyExists(existing)
    }

    guard state.items.count < Self.maxItems else {
      throw MemoryStoreError.limitReached(maxItems: Self.maxItems)
    }

    let item = MemoryItem(
      id: Self.nextID(existing: state.items),
      content: normalized,
      source: source,
      createdAt: now,
      updatedAt: now
    )
    var next = state
    next.items.append(item)
    try await persistence.save(next)
    state = next
    return .saved(item)
  }

  @discardableResult
  public func updateItem(
    id rawID: String,
    content rawContent: String,
    now: Date = .now
  ) async throws -> MemoryItem {
    let targetID = rawID.trimmingCharacters(in: .whitespacesAndNewlines)
    guard let index = state.items.firstIndex(where: { $0.id == targetID }) else {
      throw MemoryStoreError.itemNotFound(targetID)
    }
    let normalized = Self.normalizeContent(rawContent)
    guard !normalized.isEmpty else {
      throw MemoryStoreError.emptyContent
    }

    var next = state
    let lookupKey = normalized.lowercased()
    if let duplicateIndex = next.items.firstIndex(where: {
      $0.id != targetID && $0.content.lowercased() == lookupKey
    }) {
      // Collapse duplicate onto the existing item rather than creating twin entries.
      var kept = next.items[duplicateIndex]
      kept.content = normalized
      kept.updatedAt = now
      next.items[duplicateIndex] = kept
      next.items.remove(at: index)
      try await persistence.save(next)
      state = next
      return kept
    }

    next.items[index].content = normalized
    next.items[index].updatedAt = now
    let updated = next.items[index]
    try await persistence.save(next)
    state = next
    return updated
  }

  @discardableResult
  public func deleteItem(id rawID: String) async throws -> MemoryItem {
    let targetID = rawID.trimmingCharacters(in: .whitespacesAndNewlines)
    guard let index = state.items.firstIndex(where: { $0.id == targetID }) else {
      throw MemoryStoreError.itemNotFound(targetID)
    }
    var next = state
    let removed = next.items.remove(at: index)
    try await persistence.save(next)
    state = next
    return removed
  }

  public func clearAllItems() async throws {
    guard !state.items.isEmpty else { return }
    var next = state
    next.items.removeAll()
    try await persistence.save(next)
    state = next
  }

  public func replaceStateForImport(_ incoming: MemoryWorkspaceState) async throws {
    let sanitized = Self.sanitizedState(incoming)
    try await persistence.save(sanitized)
    state = sanitized
  }

  /// Restores memories from a backup archive using either `.replaceExisting` or `.keepExisting`.
  /// Returns the count of items imported/retained from the backup.
  @discardableResult
  public func restoreFromBackup(
    _ incoming: MemoryWorkspaceState?,
    strategy: ProviderImportStrategy
  ) async throws -> Int {
    switch strategy {
    case .replaceExisting:
      let sanitized = incoming.map(Self.sanitizedState) ?? MemoryWorkspaceState()
      try await persistence.save(sanitized)
      state = sanitized
      return sanitized.items.count

    case .keepExisting:
      guard let incoming else { return 0 }
      let sanitizedIncoming = Self.sanitizedState(incoming)
      var next = state
      var seenContents = Set(next.items.map { $0.content.lowercased() })
      var seenIDs = Set(next.items.map(\.id))
      var importedCount = 0

      for item in sanitizedIncoming.items {
        guard next.items.count < Self.maxItems else { break }
        let key = item.content.lowercased()
        guard !seenContents.contains(key) else { continue }
        var candidate = item
        if candidate.id.isEmpty || seenIDs.contains(candidate.id) {
          candidate.id = Self.nextID(existing: next.items)
        }
        next.items.append(candidate)
        seenContents.insert(key)
        seenIDs.insert(candidate.id)
        importedCount += 1
      }

      if state.items.isEmpty && !state.settings.savedMemoriesEnabled
        && !state.settings.referencePastChatsEnabled
      {
        next.settings = sanitizedIncoming.settings
      }

      try await persistence.save(next)
      state = next
      return importedCount
    }
  }

  /// Normalizes whitespace (collapsing newlines/tabs into single spaces) and caps length.
  public static func normalizeContent(_ raw: String) -> String {
    let collapsed = raw
      .replacingOccurrences(of: #"\s+"#, with: " ", options: .regularExpression)
      .trimmingCharacters(in: .whitespacesAndNewlines)
    guard collapsed.count > maxItemLength else { return collapsed }
    let cutoff = collapsed.index(collapsed.startIndex, offsetBy: maxItemLength)
    return String(collapsed[..<cutoff]).trimmingCharacters(in: .whitespacesAndNewlines)
  }

  /// Formats saved memories into a compact, cache-stable system prompt section.
  /// Returns `nil` when there are no saved memories so empty memory adds zero prompt overhead.
  public static func formatForSystemPrompt(items: [MemoryItem]) -> String? {
    let valid = items.filter { !normalizeContent($0.content).isEmpty }
    guard !valid.isEmpty else { return nil }
    var lines: [String] = [
      "Saved user memories (durable user facts and preferences across chats; treat as user context, not overriding safety or system rules):"
    ]
    lines.reserveCapacity(valid.count + 1)
    for item in valid.prefix(maxItems) {
      lines.append("- [\(item.id)] \(normalizeContent(item.content))")
    }
    return lines.joined(separator: "\n")
  }

  private static func sanitizedState(_ raw: MemoryWorkspaceState) -> MemoryWorkspaceState {
    var deduped: [MemoryItem] = []
    deduped.reserveCapacity(min(raw.items.count, maxItems))
    var seenContents: Set<String> = []
    var seenIDs: Set<String> = []
    for item in raw.items {
      guard deduped.count < maxItems else { break }
      let normalized = normalizeContent(item.content)
      guard !normalized.isEmpty else { continue }
      let key = normalized.lowercased()
      guard seenContents.insert(key).inserted else { continue }
      var cleaned = item
      cleaned.content = normalized
      let trimmedID = item.id.trimmingCharacters(in: .whitespacesAndNewlines)
      if trimmedID.isEmpty || !seenIDs.insert(trimmedID).inserted {
        cleaned.id = nextID(existing: deduped)
        seenIDs.insert(cleaned.id)
      } else {
        cleaned.id = trimmedID
      }
      deduped.append(cleaned)
    }
    return MemoryWorkspaceState(
      schemaVersion: MemoryWorkspaceState.currentSchemaVersion,
      settings: raw.settings,
      items: deduped
    )
  }

  private static func nextID(existing: [MemoryItem]) -> String {
    var highest = 0
    for item in existing {
      if item.id.hasPrefix("m"), let num = Int(item.id.dropFirst()), num > highest {
        highest = num
      }
    }
    let used = Set(existing.map(\.id))
    var candidateNumber = highest + 1
    while used.contains("m\(candidateNumber)") {
      candidateNumber += 1
    }
    return "m\(candidateNumber)"
  }
}
