import Foundation
import ImageIO
import UniformTypeIdentifiers

/// Metadata-only description of a stored blob. Lets list surfaces show name,
/// size, and type without loading any bytes (the HEAD-request analog).
public struct AttachmentBlobMetadata: Codable, Sendable, Equatable {
  public var filename: String
  public var mimeType: String
  public var byteCount: Int
  public var createdAt: Date

  public init(filename: String, mimeType: String, byteCount: Int, createdAt: Date) {
    self.filename = filename
    self.mimeType = mimeType
    self.byteCount = byteCount
    self.createdAt = createdAt
  }
}

public extension AttachmentBlobMetadata {
  /// Placeholder metadata for a blob whose index row was never written (older
  /// writes, crashes between blob and index). Size is unknown until read.
  static func unknown(mimeType: String = "application/octet-stream") -> Self {
    AttachmentBlobMetadata(filename: "", mimeType: mimeType, byteCount: 0, createdAt: .distantPast)
  }
}

public struct AttachmentBlobWriteItem: Sendable {
  public var id: String
  public var data: Data
  public var metadata: AttachmentBlobMetadata?

  public init(id: String, data: Data, metadata: AttachmentBlobMetadata? = nil) {
    self.id = id
    self.data = data
    self.metadata = metadata
  }
}

/// Stores attachment byte payloads as individual files keyed by ID so
/// workspace JSON stays metadata-only (see `ConversationStore.persist`).
/// Reads are on demand — the "remote image" model: rows carry IDs and
/// metadata only, and bytes (originals or downsampled derivatives) are
/// fetched when a surface actually displays or sends them.
public protocol AttachmentBlobStoring: Sendable {
  /// Writes the payload unless the ID is already stored. Idempotent; safe to
  /// call on every persist. `metadata` is optional; when supplied it feeds
  /// the index so lists can describe the file without reading bytes.
  func writeIfAbsent(
    _ id: String,
    data: Data,
    metadata: AttachmentBlobMetadata?
  ) async throws
  /// Batch-writes multiple blobs and flushes the metadata index once.
  func writeBatchIfAbsent(_ items: [AttachmentBlobWriteItem]) async throws
  /// Returns nil when no blob exists for the ID.
  func loadData(_ id: String) async throws -> Data?
  /// Index lookup without touching bytes. nil when the blob is not stored.
  func metadata(for id: String) async throws -> AttachmentBlobMetadata?
  /// Downsampled variant generated from the original on first request and
  /// persisted under the derived directory afterwards. nil when the original
  /// is missing or cannot be decoded as an image.
  func thumbnailData(_ id: String, maxPixelSize: CGFloat) async throws -> Data?
  func deleteIDs(_ ids: Set<String>) async throws
  func storedIDs() async throws -> Set<String>
  /// Local disk URL for the stored blob when backed by files on disk.
  func blobFileURL(_ id: String) async -> URL?
  /// Loads raw cached extraction bytes derived from the blob, or nil on miss.
  func loadDerivedExtractedData(for blobID: String, cacheKey: String) async -> Data?
  /// Persists rebuildable extraction bytes under the derived cache.
  func saveDerivedExtractedData(_ data: Data, for blobID: String, cacheKey: String) async
}

public extension AttachmentBlobStoring {
  func blobFileURL(_ id: String) async -> URL? { nil }
  func loadDerivedExtractedData(for blobID: String, cacheKey: String) async -> Data? { nil }
  func saveDerivedExtractedData(_ data: Data, for blobID: String, cacheKey: String) async {}
  /// Back-compat overload for callers that have no metadata (tests, imports
  /// of byte-only payloads).
  func writeIfAbsent(_ id: String, data: Data) async throws {
    try await writeIfAbsent(id, data: data, metadata: nil)
  }

  func writeBatchIfAbsent(_ items: [AttachmentBlobWriteItem]) async throws {
    for item in items {
      try await writeIfAbsent(item.id, data: item.data, metadata: item.metadata)
    }
  }
}

/// One shared index for the blob directory: id → metadata, written
/// atomically alongside blob mutations and rebuilt from the directory
/// listing when missing or unreadable. The directory stays authoritative —
/// the index is a cache, never trusted over what is on disk (the same rule
/// as the conversations index cache).
struct AttachmentBlobIndex: Codable, Sendable {
  var schemaVersion: Int = 1
  var entries: [String: AttachmentBlobMetadata] = [:]
}

private enum AttachmentBlobIndexSupport {
  static func decode(_ data: Data) -> AttachmentBlobIndex? {
    let decoder = JSONDecoder()
    decoder.dateDecodingStrategy = .iso8601
    return try? decoder.decode(AttachmentBlobIndex.self, from: data)
  }

  static func encode(_ index: AttachmentBlobIndex) -> Data? {
    let encoder = JSONEncoder()
    encoder.dateEncodingStrategy = .iso8601
    encoder.outputFormatting = [.sortedKeys]
    return try? encoder.encode(index)
  }
}

public actor FileAttachmentBlobStore: AttachmentBlobStoring {
  static let derivedDirectoryName = "derived"
  static let extractedSubdirectoryName = "extracted"
  static let indexFileName = "index.json"

  private let directory: URL
  private let fileManager: FileManager
  /// Lazily-seeded cache of what is on disk so repeated writes during stream
  /// persistence never stat the directory.
  private var knownIDs: Set<String>?
  private var index: AttachmentBlobIndex?

  public init(directory: URL, fileManager: FileManager = .default) {
    self.directory = directory
    self.fileManager = fileManager
  }

  public func writeIfAbsent(
    _ id: String,
    data: Data,
    metadata: AttachmentBlobMetadata?
  ) async throws {
    try await writeBatchIfAbsent([
      AttachmentBlobWriteItem(id: id, data: data, metadata: metadata)
    ])
  }

  public func writeBatchIfAbsent(_ items: [AttachmentBlobWriteItem]) async throws {
    guard !items.isEmpty else { return }

    var known = knownIDs ?? Self.blobIDs(
      fromContents: (try? fileManager.contentsOfDirectory(atPath: directory.path)) ?? []
    )
    var didEnsureDirectory = false
    var pendingIndexUpdates: [(String, AttachmentBlobMetadata)] = []

    for item in items {
      guard !item.data.isEmpty else { continue }
      guard Self.isValidID(item.id) else {
        throw ProviderError.invalidRequest("Attachment blob ID is not usable as a file name.")
      }
      if known.contains(item.id) { continue }

      if !didEnsureDirectory {
        try fileManager.createDirectory(at: directory, withIntermediateDirectories: true)
        didEnsureDirectory = true
      }
      let target = url(for: item.id)
      if !fileManager.fileExists(atPath: target.path) {
        try item.data.write(to: target, options: .atomic)
      }
      known.insert(item.id)
      if let metadata = item.metadata {
        pendingIndexUpdates.append((item.id, metadata))
      }
    }

    knownIDs = known

    // Index last in one atomic write: a crash between blobs and index leaves
    // only sweepable orphan blobs, never metadata pointing at nothing.
    if !pendingIndexUpdates.isEmpty {
      updateIndex { index in
        for (id, metadata) in pendingIndexUpdates {
          index.entries[id] = metadata
        }
      }
    }
  }

  public func loadData(_ id: String) async throws -> Data? {
    guard Self.isValidID(id) else { return nil }
    guard fileManager.fileExists(atPath: url(for: id).path) else { return nil }
    return try Data(contentsOf: url(for: id), options: .mappedIfSafe)
  }

  public func blobFileURL(_ id: String) async -> URL? {
    guard Self.isValidID(id) else { return nil }
    let target = url(for: id)
    guard fileManager.fileExists(atPath: target.path) else { return nil }
    return target
  }

  public func loadDerivedExtractedData(for blobID: String, cacheKey: String) async -> Data? {
    guard Self.isValidID(blobID) else { return nil }
    let fileURL = extractedURL(for: blobID, cacheKey: cacheKey)
    guard let data = try? Data(contentsOf: fileURL, options: .mappedIfSafe), !data.isEmpty else {
      return nil
    }
    return data
  }

  public func saveDerivedExtractedData(
    _ data: Data,
    for blobID: String,
    cacheKey: String
  ) async {
    guard Self.isValidID(blobID), !data.isEmpty else { return }
    do {
      try ensureDerivedDirectory()
      try fileManager.createDirectory(at: extractedDirectory, withIntermediateDirectories: true)
      try data.write(to: extractedURL(for: blobID, cacheKey: cacheKey), options: .atomic)
    } catch {
      // Derived cache writes are best-effort and always rebuildable.
    }
  }

  public func metadata(for id: String) async throws -> AttachmentBlobMetadata? {
    guard Self.isValidID(id) else { return nil }
    guard try await storedIDs().contains(id) else { return nil }
    if let existing = currentIndex().entries[id], existing.byteCount > 0,
      !existing.filename.isEmpty
    {
      return existing
    }
    // Legacy blob written before the index existed, or a placeholder row
    // from an index rebuild: fill what we can from file attributes (never
    // reading the bytes) and persist it so later lookups are cheap.
    var filled = currentIndex().entries[id] ?? .unknown()
    if let attributes = try? fileManager.attributesOfItem(atPath: url(for: id).path) {
      if let size = attributes[.size] as? Int, size > 0 { filled.byteCount = size }
      if let created = attributes[.creationDate] as? Date { filled.createdAt = created }
    }
    updateIndex { $0.entries[id] = filled }
    return filled
  }

  public func thumbnailData(_ id: String, maxPixelSize: CGFloat) async throws -> Data? {
    guard Self.isValidID(id), maxPixelSize > 0 else { return nil }
    let clamped = Int(maxPixelSize.rounded(.up))
    let derivedURL = derivedURL(for: id, maxPixelSize: clamped)
    let originalURL = url(for: id)

    // Run both derived cache reads and ImageIO downsampling off the actor so
    // concurrent thumbnail tiles never serialize behind one disk read or slow photo.
    let result = await Task.detached(priority: .utility) { () -> (data: Data, shouldPersist: Bool)? in
      if let cached = try? Data(contentsOf: derivedURL, options: .mappedIfSafe), !cached.isEmpty {
        return (cached, false)
      }
      guard let original = try? Data(contentsOf: originalURL, options: .mappedIfSafe),
        !original.isEmpty
      else {
        return nil
      }
      guard let thumbnail = Self.downsampledThumbnail(from: original, maxPixelSize: CGFloat(clamped)) else {
        return nil
      }
      return (thumbnail, true)
    }.value

    guard let result else { return nil }
    if result.shouldPersist {
      try? ensureDerivedDirectory()
      try? result.data.write(to: derivedURL, options: .atomic)
    }
    return result.data
  }

  public func deleteIDs(_ ids: Set<String>) async throws {
    guard !ids.isEmpty else { return }
    let validIDs = Set(ids.filter(Self.isValidID))
    var removedIDs = Set<String>()

    for id in validIDs {
      let target = url(for: id)
      if fileManager.fileExists(atPath: target.path) {
        try? fileManager.removeItem(at: target)
      }
      if !fileManager.fileExists(atPath: target.path) {
        knownIDs?.remove(id)
        removedIDs.insert(id)
      }
    }

    // Thumbnail files are named `<blob-id>-<pixel-size>`. Enumerate once so a
    // bulk orphan sweep remains O(files + deleted IDs), and parse the numeric
    // size suffix instead of using a raw prefix match (which could collide
    // with another imported ID that happens to start with the same text).
    let derivedNames = (try? fileManager.contentsOfDirectory(atPath: derivedDirectory.path)) ?? []
    for name in derivedNames where name != Self.extractedSubdirectoryName {
      let ownerID = Self.derivedBlobID(from: name)
      let isLegacyExactName = removedIDs.contains(name)
      guard isLegacyExactName || ownerID.map(removedIDs.contains) == true else { continue }
      try? fileManager.removeItem(
        at: derivedDirectory.appendingPathComponent(name, isDirectory: false)
      )
    }

    let extractedNames = (try? fileManager.contentsOfDirectory(atPath: extractedDirectory.path)) ?? []
    for name in extractedNames {
      guard let ownerID = Self.extractedBlobID(from: name), removedIDs.contains(ownerID) else {
        continue
      }
      try? fileManager.removeItem(
        at: extractedDirectory.appendingPathComponent(name, isDirectory: false)
      )
    }

    let indexRemovals = removedIDs.union(ids.subtracting(validIDs))
    if !indexRemovals.isEmpty {
      updateIndex { index in
        for id in indexRemovals { index.entries.removeValue(forKey: id) }
      }
    }
  }

  /// Removes derived thumbnail files whose parent blob no longer exists and
  /// ensures the regenerable `derived/` cache directory is excluded from iCloud
  /// Backup.
  public func sweepOrphanedDerivatives(validBlobIDs: Set<String>? = nil) async {
    guard fileManager.fileExists(atPath: derivedDirectory.path) else { return }
    excludeDerivedDirectoryFromBackup()

    let liveIDs: Set<String>
    if let validBlobIDs {
      liveIDs = validBlobIDs
    } else if let stored = try? await storedIDs() {
      liveIDs = stored
    } else {
      return
    }

    let derivedNames = (try? fileManager.contentsOfDirectory(atPath: derivedDirectory.path)) ?? []
    for name in derivedNames where name != Self.extractedSubdirectoryName {
      let ownerID: String?
      if let parsed = Self.derivedBlobID(from: name) {
        ownerID = parsed
      } else if Self.isValidID(name) {
        ownerID = name
      } else {
        ownerID = nil
      }
      guard let ownerID, !liveIDs.contains(ownerID) else { continue }
      try? fileManager.removeItem(
        at: derivedDirectory.appendingPathComponent(name, isDirectory: false)
      )
    }

    let extractedNames = (try? fileManager.contentsOfDirectory(atPath: extractedDirectory.path)) ?? []
    for name in extractedNames {
      guard let ownerID = Self.extractedBlobID(from: name), !liveIDs.contains(ownerID) else {
        continue
      }
      try? fileManager.removeItem(
        at: extractedDirectory.appendingPathComponent(name, isDirectory: false)
      )
    }
  }

  /// Removes every regenerable thumbnail and extracted-text cache file under
  /// `derived/` to reclaim local disk space without affecting original
  /// attachments or library files.
  @discardableResult
  public func clearDerivedCache() async -> Int {
    guard fileManager.fileExists(atPath: derivedDirectory.path) else { return 0 }
    let derivedNames = (try? fileManager.contentsOfDirectory(atPath: derivedDirectory.path)) ?? []
    var removed = 0
    for name in derivedNames {
      if name == Self.extractedSubdirectoryName {
        let extractedNames = (try? fileManager.contentsOfDirectory(atPath: extractedDirectory.path)) ?? []
        for extractedName in extractedNames {
          let target = extractedDirectory.appendingPathComponent(extractedName, isDirectory: false)
          if (try? fileManager.removeItem(at: target)) != nil {
            removed += 1
          }
        }
        continue
      }
      let target = derivedDirectory.appendingPathComponent(name, isDirectory: false)
      if (try? fileManager.removeItem(at: target)) != nil {
        removed += 1
      }
    }
    return removed
  }

  public func storedIDs() async throws -> Set<String> {
    if let knownIDs { return knownIDs }
    try fileManager.createDirectory(at: directory, withIntermediateDirectories: true)
    let contents = try fileManager.contentsOfDirectory(atPath: directory.path)
    let ids = Self.blobIDs(fromContents: contents)
    knownIDs = ids
    return ids
  }

  /// Directory contents minus the derived subdirectory and the index file,
  /// which live alongside the blobs but are not blobs.
  private static func blobIDs(fromContents contents: [String]) -> Set<String> {
    Set(contents.filter { $0 != derivedDirectoryName && $0 != indexFileName })
  }

  /// Rebuilds a missing/unreadable index from the directory listing. Sizes
  /// are unknown without reading each blob, so rows carry placeholder
  /// metadata; `metadata(for:)` fills real sizes from file attributes on
  /// demand. Invoked by the app once at startup.
  public func rebuildIndexIfMissing() async throws {
    guard currentIndex().entries.isEmpty else { return }
    let ids = try await storedIDs()
    guard !ids.isEmpty else { return }
    var rebuilt = AttachmentBlobIndex()
    let existing = index?.entries ?? [:]
    for id in ids {
      rebuilt.entries[id] = existing[id] ?? .unknown()
    }
    index = rebuilt
    persistIndex()
  }

  /// Backfills placeholder index rows with real file sizes (attributes, not
  /// byte reads). Safe to call repeatedly; only placeholder rows are touched.
  public func fillUnknownMetadata() async throws {
    let current = currentIndex()
    guard current.entries.contains(where: { $0.value.byteCount == 0 }) else { return }
    var updated = current
    for (id, entry) in updated.entries where entry.byteCount == 0 {
      guard let attributes = try? fileManager.attributesOfItem(atPath: url(for: id).path),
        let size = attributes[.size] as? Int, size > 0
      else { continue }
      updated.entries[id]?.byteCount = size
    }
    index = updated
    persistIndex()
  }

  // MARK: - Index

  private func currentIndex() -> AttachmentBlobIndex {
    if let index { return index }
    let loaded: AttachmentBlobIndex
    if let data = try? Data(contentsOf: indexURL),
      let decoded = AttachmentBlobIndexSupport.decode(data)
    {
      loaded = decoded
    } else {
      loaded = AttachmentBlobIndex()
    }
    index = loaded
    return loaded
  }

  private func updateIndex(_ mutation: (inout AttachmentBlobIndex) -> Void) {
    var value = currentIndex()
    mutation(&value)
    index = value
    persistIndex()
  }

  private func persistIndex() {
    guard let data = AttachmentBlobIndexSupport.encode(currentIndex()) else { return }
    try? fileManager.createDirectory(at: directory, withIntermediateDirectories: true)
    try? data.write(to: indexURL, options: .atomic)
  }

  // MARK: - Derived thumbnails

  /// ImageIO downsample so a 20 MB JPEG never materializes as a full-size
  /// bitmap just to fill a small tile. Opaque images re-encode as JPEG (much
  /// faster and smaller on disk); images with an alpha channel keep PNG.
  static func downsampledThumbnail(from data: Data, maxPixelSize: CGFloat) -> Data? {
    let sourceOptions = [kCGImageSourceShouldCache: false] as CFDictionary
    guard let source = CGImageSourceCreateWithData(data as CFData, sourceOptions) else {
      return nil
    }
    let thumbnailOptions = [
      kCGImageSourceCreateThumbnailFromImageAlways: true,
      kCGImageSourceCreateThumbnailWithTransform: true,
      kCGImageSourceShouldCacheImmediately: true,
      kCGImageSourceThumbnailMaxPixelSize: maxPixelSize,
    ] as CFDictionary
    guard let cgImage = CGImageSourceCreateThumbnailAtIndex(source, 0, thumbnailOptions) else {
      return nil
    }
    let preserveAlpha = hasAlphaChannel(cgImage)
    let outputType = (preserveAlpha ? UTType.png : UTType.jpeg).identifier as CFString
    let outputData = NSMutableData()
    guard let output = CGImageDestinationCreateWithData(outputData, outputType, 1, nil) else {
      return nil
    }
    let destinationOptions: CFDictionary? = preserveAlpha
      ? nil
      : ([kCGImageDestinationLossyCompressionQuality: 0.82] as CFDictionary)
    CGImageDestinationAddImage(output, cgImage, destinationOptions)
    guard CGImageDestinationFinalize(output) else { return nil }
    return outputData as Data
  }

  private static func hasAlphaChannel(_ cgImage: CGImage) -> Bool {
    switch cgImage.alphaInfo {
    case .none, .noneSkipFirst, .noneSkipLast:
      return false
    case .premultipliedFirst, .premultipliedLast, .first, .last, .alphaOnly:
      return true
    @unknown default:
      return true
    }
  }

  private static func derivedBlobID(from fileName: String) -> String? {
    guard let separator = fileName.lastIndex(of: "-") else { return nil }
    let id = String(fileName[..<separator])
    let suffix = fileName[fileName.index(after: separator)...]
    guard !id.isEmpty, !suffix.isEmpty, suffix.allSatisfy({ $0.isNumber }), isValidID(id) else {
      return nil
    }
    return id
  }

  private static func extractedBlobID(from fileName: String) -> String? {
    guard let range = fileName.range(of: "--") else { return nil }
    let id = String(fileName[..<range.lowerBound])
    return isValidID(id) ? id : nil
  }

  private func extractedURL(for id: String, cacheKey: String) -> URL {
    let safeKey = String(cacheKey.map { ch in
      ch.isASCII && (ch.isLetter || ch.isNumber || ch == "." || ch == "_" || ch == "-") ? ch : "_"
    })
    let suffix = safeKey.isEmpty ? "default" : safeKey
    return extractedDirectory.appendingPathComponent("\(id)--\(suffix).json", isDirectory: false)
  }

  private func derivedURL(for id: String, maxPixelSize: Int) -> URL {
    derivedDirectory
      .appendingPathComponent("\(id)-\(maxPixelSize)", isDirectory: false)
  }

  private func ensureDerivedDirectory() throws {
    try fileManager.createDirectory(at: derivedDirectory, withIntermediateDirectories: true)
    excludeDerivedDirectoryFromBackup()
  }

  private func excludeDerivedDirectoryFromBackup() {
    var directoryURL = derivedDirectory
    var values = URLResourceValues()
    values.isExcludedFromBackup = true
    try? directoryURL.setResourceValues(values)
  }

  private var derivedDirectory: URL {
    directory.appendingPathComponent(Self.derivedDirectoryName, isDirectory: true)
  }

  private var extractedDirectory: URL {
    derivedDirectory.appendingPathComponent(Self.extractedSubdirectoryName, isDirectory: true)
  }

  private var indexURL: URL {
    directory.appendingPathComponent(Self.indexFileName, isDirectory: false)
  }

  private func url(for id: String) -> URL {
    directory.appendingPathComponent(id, isDirectory: false)
  }

  /// Blob names are generated UUIDs. Imported payloads could carry hostile
  /// strings, so anything outside the lowercase-hex/dash alphabet (UUID
  /// lowercase format) never touches disk.
  private static func isValidID(_ id: String) -> Bool {
    !id.isEmpty && id.count <= 64 && id.allSatisfy { character in
      ("a"..."z").contains(character) || ("0"..."9").contains(character) || character == "-"
    }
  }
}

public actor InMemoryAttachmentBlobStore: AttachmentBlobStoring {
  private var blobs: [String: Data]
  private var metadataByID: [String: AttachmentBlobMetadata]
  private var extractedByBlobID: [String: [String: Data]] = [:]

  public init(
    initial: [String: Data] = [:],
    initialMetadata: [String: AttachmentBlobMetadata] = [:]
  ) {
    blobs = initial
    metadataByID = initialMetadata
  }

  public func writeIfAbsent(
    _ id: String,
    data: Data,
    metadata: AttachmentBlobMetadata?
  ) async throws {
    guard !data.isEmpty else { return }
    if blobs[id] == nil {
      blobs[id] = data
      if let metadata { metadataByID[id] = metadata }
    }
  }

  public func loadData(_ id: String) async throws -> Data? {
    blobs[id]
  }

  public func metadata(for id: String) async throws -> AttachmentBlobMetadata? {
    guard blobs[id] != nil else { return nil }
    return metadataByID[id]
  }

  public func thumbnailData(_ id: String, maxPixelSize: CGFloat) async throws -> Data? {
    guard let original = blobs[id], !original.isEmpty else { return nil }
    return FileAttachmentBlobStore.downsampledThumbnail(from: original, maxPixelSize: maxPixelSize)
  }

  public func loadDerivedExtractedData(for blobID: String, cacheKey: String) async -> Data? {
    extractedByBlobID[blobID]?[cacheKey]
  }

  public func saveDerivedExtractedData(
    _ data: Data,
    for blobID: String,
    cacheKey: String
  ) async {
    guard !data.isEmpty else { return }
    var entries = extractedByBlobID[blobID] ?? [:]
    entries[cacheKey] = data
    extractedByBlobID[blobID] = entries
  }

  public func deleteIDs(_ ids: Set<String>) async throws {
    for id in ids {
      blobs.removeValue(forKey: id)
      metadataByID.removeValue(forKey: id)
      extractedByBlobID.removeValue(forKey: id)
    }
  }

  public func storedIDs() async throws -> Set<String> {
    Set(blobs.keys)
  }
}
