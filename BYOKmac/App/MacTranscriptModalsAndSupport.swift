import AppKit
import BeautifulMermaid
import CryptoKit
import Foundation
import Highlighter
import ImageIO
import MacAppFoundation
import SwiftUI
import UniformTypeIdentifiers
import os

// MARK: - Full-Screen Markdown Table Sheet

private struct MacMarkdownTablePalette: Sendable {
  let isDark: Bool
  let themeID: MacAppThemeID
  let cardBackground: Color
  let headerRowBackground: Color
  let evenRowBackground: Color
  let oddRowBackground: Color
  let codeChipBackground: Color
  let headerDivider: Color
  let rowDivider: Color
  let borderColor: Color
  let primaryForeground: Color
  let secondaryForeground: Color
  let accentColor: Color

  @MainActor
  init(colorScheme: ColorScheme) {
    let hasPro = MacPurchaseStore.manager.hasPro
    let resolvedThemeID = MacThemeFoundation.store.effectiveThemeID(hasPro: hasPro)
    let palette = MacThemeFoundation.store
      .currentTheme(hasPro: hasPro)
      .palette
    let canvas = palette.canvas
    let surface = palette.surface
    let separator = palette.separator
    let codeSurface = palette.codeSurface

    isDark = colorScheme == .dark
    themeID = resolvedThemeID
    borderColor = separator
    primaryForeground = palette.textPrimary
    secondaryForeground = palette.textMuted
    accentColor = palette.accent

    if colorScheme == .dark {
      cardBackground = surface
      headerRowBackground = codeSurface.opacity(0.76)
      evenRowBackground = surface
      oddRowBackground = surface
      codeChipBackground = canvas.opacity(0.72)
      headerDivider = separator.opacity(0.85)
      rowDivider = separator.opacity(0.48)
    } else {
      cardBackground = surface
      headerRowBackground = codeSurface.opacity(0.65)
      evenRowBackground = surface
      oddRowBackground = surface
      codeChipBackground = codeSurface
      headerDivider = separator.opacity(0.85)
      rowDivider = separator.opacity(0.50)
    }
  }
}

private struct MacMarkdownTableGrid: View {
  let table: MacParsedMarkdownTable
  let columnWidths: [CGFloat]
  let totalWidth: CGFloat
  let fontSize: CGFloat
  let palette: MacMarkdownTablePalette

  var body: some View {
    VStack(alignment: .leading, spacing: 0) {
      rowView(
        cells: table.headers,
        isHeader: true,
        background: palette.headerRowBackground
      )

      if !table.rows.isEmpty {
        Rectangle()
          .fill(palette.headerDivider)
          .frame(height: 0.75)

        ForEach(Array(table.rows.enumerated()), id: \.offset) { rowIndex, row in
          rowView(
            cells: row,
            isHeader: false,
            background: rowIndex.isMultiple(of: 2)
              ? palette.evenRowBackground
              : palette.oddRowBackground
          )

          if rowIndex < table.rows.count - 1 {
            Rectangle()
              .fill(palette.rowDivider)
              .frame(height: 0.5)
          }
        }
      }
    }
    .frame(width: totalWidth, alignment: .leading)
  }

  private func rowView(
    cells: [String],
    isHeader: Bool,
    background: Color
  ) -> some View {
    HStack(alignment: .top, spacing: 0) {
      ForEach(Array(columnWidths.enumerated()), id: \.offset) { colIndex, columnWidth in
        let cellText = colIndex < cells.count ? cells[colIndex] : ""
        let alignment = colIndex < table.alignments.count ? table.alignments[colIndex] : .leading

        MacMarkdownTableCellView(
          text: cellText,
          alignment: alignment,
          isHeader: isHeader,
          fontSize: isHeader ? max(11.5, fontSize * 0.96) : fontSize,
          columnWidth: columnWidth,
          palette: palette
        )
      }
    }
    .background(background)
  }
}

private struct MacMarkdownTableCellView: View {
  let text: String
  let alignment: MacTableColumnAlignment
  let isHeader: Bool
  let fontSize: CGFloat
  let columnWidth: CGFloat
  let palette: MacMarkdownTablePalette

  private var textAlignment: SwiftUI.TextAlignment {
    switch alignment {
    case .leading: .leading
    case .center: .center
    case .trailing: .trailing
    }
  }

  private var frameAlignment: Alignment {
    switch alignment {
    case .leading: .topLeading
    case .center: .top
    case .trailing: .topTrailing
    }
  }

  var body: some View {
    cellContent
      .multilineTextAlignment(textAlignment)
      .fixedSize(horizontal: false, vertical: true)
      .frame(maxWidth: .infinity, alignment: frameAlignment)
      .padding(.horizontal, MacMarkdownTableLayout.cellHorizontalPadding)
      .padding(.vertical, MacMarkdownTableLayout.cellVerticalPadding)
      .frame(width: columnWidth, alignment: frameAlignment)
  }

  @ViewBuilder
  private var cellContent: some View {
    if text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
      Text(" ")
        .font(.system(size: fontSize, weight: isHeader ? .semibold : .regular))
        .accessibilityHidden(true)
    } else if let attributed = MacMarkdownTableCellFormatter.attributedString(
      for: text,
      fontSize: fontSize,
      isHeader: isHeader,
      isDark: palette.isDark,
      themeID: palette.themeID,
      accentColor: palette.accentColor,
      codeChipBackground: palette.codeChipBackground
    ) {
      Text(attributed)
        .font(.system(size: fontSize, weight: isHeader ? .semibold : .regular))
        .monospacedDigit()
        .foregroundStyle(palette.primaryForeground)
        .lineSpacing(max(3, round(fontSize * 0.28)))
        .textSelection(.enabled)
        .tint(palette.accentColor)
    } else {
      Text(text)
        .font(.system(size: fontSize, weight: isHeader ? .semibold : .regular))
        .monospacedDigit()
        .foregroundStyle(palette.primaryForeground)
        .lineSpacing(max(3, round(fontSize * 0.28)))
        .textSelection(.enabled)
    }
  }
}

@MainActor
private enum MacMarkdownTableCellFormatter {
  private struct CacheKey: Hashable {
    let text: String
    let fontSizeTenths: Int
    let isHeader: Bool
    let isDark: Bool
    let themeID: MacAppThemeID
  }

  private enum CacheValue {
    case plain
    case rich(AttributedString)
  }

  private static var cache: [CacheKey: CacheValue] = [:]
  private static var cacheOrder: [CacheKey] = []
  private static let cacheLimit = 512
  private static let linkDetector = try? NSDataDetector(
    types: NSTextCheckingResult.CheckingType.link.rawValue
  )

  private static func needsRichFormatting(_ text: String) -> Bool {
    text.contains("*")
      || text.contains("_")
      || text.contains("`")
      || text.contains("~")
      || text.contains("[")
      || text.contains("<")
      || text.contains("\\")
      || text.contains("http://")
      || text.contains("https://")
  }

  static func attributedString(
    for text: String,
    fontSize: CGFloat,
    isHeader: Bool,
    isDark: Bool,
    themeID: MacAppThemeID,
    accentColor: Color,
    codeChipBackground: Color
  ) -> AttributedString? {
    guard needsRichFormatting(text) else { return nil }

    let key = CacheKey(
      text: text,
      fontSizeTenths: Int((fontSize * 10).rounded()),
      isHeader: isHeader,
      isDark: isDark,
      themeID: themeID
    )
    if let cached = cache[key] {
      switch cached {
      case .plain: return nil
      case .rich(let value): return value
      }
    }

    var options = AttributedString.MarkdownParsingOptions()
    options.interpretedSyntax = .inlineOnlyPreservingWhitespace
    var attributed = (try? AttributedString(markdown: text, options: options))
      ?? AttributedString(text)

    let runs = Array(attributed.runs)
    for run in runs {
      let range = run.range
      if let intent = run.inlinePresentationIntent, intent.contains(.code) {
        let isBold = isHeader || intent.contains(.stronglyEmphasized)
        attributed[range].swiftUI.font = .system(
          size: max(11, fontSize * 0.86),
          weight: isBold ? .semibold : .regular,
          design: .monospaced
        )
        attributed[range].swiftUI.backgroundColor = codeChipBackground
      }
      if run.link != nil {
        attributed[range].swiftUI.foregroundColor = accentColor
      }
    }

    let loweredText = text.lowercased()
    if loweredText.contains("http://") || loweredText.contains("https://"),
      let detector = linkDetector
    {
      let plain = String(attributed.characters)
      let fullRange = NSRange(plain.startIndex..<plain.endIndex, in: plain)
      for match in detector.matches(in: plain, range: fullRange) {
        guard let url = match.url,
          MacAnswerContentParser.isValidBrowsableURL(url),
          let stringRange = Range(match.range, in: plain)
        else { continue }

        let startOffset = plain.distance(from: plain.startIndex, to: stringRange.lowerBound)
        let endOffset = plain.distance(from: plain.startIndex, to: stringRange.upperBound)
        guard endOffset > startOffset else { continue }
        let lower = attributed.characters.index(attributed.startIndex, offsetBy: startOffset)
        let upper = attributed.characters.index(attributed.startIndex, offsetBy: endOffset)

        let targetRange = lower..<upper
        let hasLinkOrCode = attributed[targetRange].runs.contains { run in
          run.link != nil || (run.inlinePresentationIntent?.contains(.code) ?? false)
        }
        guard !hasLinkOrCode else { continue }
        attributed[targetRange].link = url
        attributed[targetRange].swiftUI.foregroundColor = accentColor
      }
    }

    cache[key] = .rich(attributed)
    cacheOrder.append(key)
    if cacheOrder.count > cacheLimit {
      cache.removeValue(forKey: cacheOrder.removeFirst())
    }
    return attributed
  }
}

struct MacFullScreenTableView: View {
  let table: MacParsedMarkdownTable
  var textSize: CGFloat = 15

  @Environment(\.dismiss) private var dismiss
  @Environment(\.colorScheme) private var colorScheme
  @State private var sheetWidth: CGFloat = 760
  @State private var showCopyPopover = false
  @State private var isCopied = false
  @State private var copyFeedbackRevision = 0

  private var cellFontSize: CGFloat {
    max(12.5, textSize * 0.92)
  }

  private var titleLabel: String {
    table.rows.isEmpty ? "Table" : "Table (\(table.columnCount) × \(table.rows.count))"
  }

  var body: some View {
    let palette = MacMarkdownTablePalette(colorScheme: colorScheme)
    let metrics = MacMarkdownTableLayout.compute(
      for: table,
      availableWidth: max(360, sheetWidth - 36),
      fontSize: cellFontSize,
      fillsWidth: true,
      maxColumnWidthOverride: 360
    )

    VStack(spacing: 0) {
      HStack(spacing: 10) {
        Label(titleLabel, systemImage: "tablecells")
          .font(.headline)

        Spacer()

        ShareLink(item: table.markdownText) {
          Image(systemName: "square.and.arrow.up")
        }
        .buttonStyle(MacIconButtonStyle())
        .help("Share table")

        Button {
          showCopyPopover.toggle()
        } label: {
          Image(systemName: isCopied ? "checkmark" : "doc.on.doc")
            .font(.system(size: 12.5, weight: .semibold))
            .foregroundStyle(isCopied ? palette.accentColor : palette.secondaryForeground)
        }
        .buttonStyle(MacIconButtonStyle())
        .popover(isPresented: $showCopyPopover, arrowEdge: .bottom) {
          MacThemedActionPopoverContainer(minWidth: 196) {
            MacThemedPopoverActionRow(
              title: "Copy as Markdown",
              systemImage: "doc.plaintext"
            ) {
              showCopyPopover = false
              copyTable(table.markdownText)
            }
            MacThemedPopoverActionRow(
              title: "Copy for Spreadsheets",
              systemImage: "tablecells"
            ) {
              showCopyPopover = false
              copyTable(table.tsvText)
            }
          }
          .presentationBackground(MacDesignTokens.Colors.surface)
        }
        .help("Copy table")
        .accessibilityLabel("Copy Table")

        Button("Done") { dismiss() }
          .buttonStyle(MacActionButtonStyle(.secondary, size: .small))
          .keyboardShortcut(.cancelAction)
      }
      .padding(14)

      Divider()

      ScrollView([.horizontal, .vertical]) {
        MacMarkdownTableGrid(
          table: table,
          columnWidths: metrics.columnWidths,
          totalWidth: metrics.totalWidth,
          fontSize: cellFontSize,
          palette: palette
        )
        .background(palette.cardBackground)
        .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
        .overlay {
          RoundedRectangle(cornerRadius: 12, style: .continuous)
            .stroke(palette.borderColor.opacity(0.85), lineWidth: 0.75)
        }
        .padding(18)
      }
      .background(MacDesignTokens.Colors.canvas)
      .onGeometryChange(for: CGFloat.self) { proxy in
        proxy.size.width
      } action: { newWidth in
        if newWidth > 1, abs(newWidth - sheetWidth) > 1 {
          sheetWidth = newWidth
        }
      }
    }
    .frame(
      minWidth: MacDesignTokens.Sheet.previewMinWidth,
      idealWidth: MacDesignTokens.Sheet.previewIdealWidth,
      minHeight: MacDesignTokens.Sheet.previewMinHeight,
      idealHeight: MacDesignTokens.Sheet.previewIdealHeight
    )
    .environment(
      \.openURL,
      OpenURLAction { url in
        guard MacAnswerContentParser.isValidBrowsableURL(url) else {
          return .systemAction
        }
        NSWorkspace.shared.open(url)
        return .handled
      }
    )
    .task(id: copyFeedbackRevision) {
      guard copyFeedbackRevision > 0 else { return }
      try? await Task.sleep(for: .seconds(1.4))
      guard !Task.isCancelled else { return }
      withAnimation(.easeOut(duration: 0.18)) {
        isCopied = false
      }
    }
  }

  private func copyTable(_ payload: String) {
    NSPasteboard.general.clearContents()
    NSPasteboard.general.setString(payload, forType: .string)
    withAnimation(.easeOut(duration: 0.18)) {
      isCopied = true
    }
    copyFeedbackRevision += 1
  }
}

// MARK: - Image Work Limiter & Markdown Image Fetch / Cache Support

/// Limits concurrent chat image fetches and ImageIO decodes so opening a
/// conversation with dozens of images stays responsive instead of saturating
/// CPU and memory all at once.
actor MacImageWorkLimiter {
  static let shared = MacImageWorkLimiter(
    maxConcurrent: max(2, min(4, ProcessInfo.processInfo.activeProcessorCount - 1))
  )

  private let maxConcurrent: Int
  private var activeCount = 0
  private var waiters: [(id: UUID, continuation: CheckedContinuation<Bool, Never>)] = []

  init(maxConcurrent: Int) {
    self.maxConcurrent = max(1, maxConcurrent)
  }

  func run<T: Sendable>(
    _ operation: @Sendable () async -> T?
  ) async -> T? {
    guard await acquirePermit() else { return nil }
    defer { releasePermit() }
    guard !Task.isCancelled else { return nil }
    return await operation()
  }

  func acquirePermit() async -> Bool {
    if Task.isCancelled { return false }
    if activeCount < maxConcurrent {
      activeCount += 1
      return true
    }
    let waiterID = UUID()
    return await withTaskCancellationHandler {
      await withCheckedContinuation { continuation in
        if Task.isCancelled {
          continuation.resume(returning: false)
        } else {
          waiters.append((id: waiterID, continuation: continuation))
        }
      }
    } onCancel: {
      Task { await self.cancelWaiter(id: waiterID) }
    }
  }

  private func cancelWaiter(id: UUID) {
    if let index = waiters.firstIndex(where: { $0.id == id }) {
      let waiter = waiters.remove(at: index)
      waiter.continuation.resume(returning: false)
    }
  }

  func releasePermit() {
    if !waiters.isEmpty {
      let next = waiters.removeFirst()
      next.continuation.resume(returning: true)
      return
    }
    activeCount = max(0, activeCount - 1)
  }
}

private struct MacLoadedMarkdownImage: Sendable {
  let data: Data
  let filename: String
  let mimeType: String
}

private actor MacMarkdownImageLoadCoordinator {
  static let shared = MacMarkdownImageLoadCoordinator()

  private var inFlight: [String: Task<MacLoadedMarkdownImage?, Never>] = [:]

  func load(
    key: String,
    operation: @escaping @Sendable () async -> MacLoadedMarkdownImage?
  ) async -> MacLoadedMarkdownImage? {
    if let existing = inFlight[key] {
      return await existing.value
    }
    let task = Task(priority: .utility) {
      await operation()
    }
    inFlight[key] = task
    let result = await task.value
    inFlight.removeValue(forKey: key)
    return result
  }
}

private nonisolated enum MacMarkdownImageDiskCache {
  private static let maxFileCount = 150
  private static let maxTotalBytes = 64 * 1_024 * 1_024
  private static let pruneWriteInterval = 32
  private static let writeCounter = OSAllocatedUnfairLock(initialState: 0)

  private static var directoryURL: URL? {
    FileManager.default.urls(for: .cachesDirectory, in: .userDomainMask)
      .first?
      .appendingPathComponent("BYOKchat-MarkdownImages", isDirectory: true)
  }

  private static func fileURL(for key: String) -> URL? {
    guard let directory = directoryURL else { return nil }
    let digest = key.hasPrefix("mdimg::") ? String(key.dropFirst("mdimg::".count)) : key
    guard !digest.isEmpty,
      digest.unicodeScalars.allSatisfy({
        ($0.value >= 48 && $0.value <= 57) || ($0.value >= 97 && $0.value <= 102)
      })
    else {
      return nil
    }
    return directory.appendingPathComponent(digest, isDirectory: false)
  }

  static func read(for key: String) -> Data? {
    guard let url = fileURL(for: key),
      let data = try? Data(contentsOf: url, options: .mappedIfSafe),
      !data.isEmpty
    else {
      return nil
    }
    return data
  }

  static func write(_ data: Data, for key: String) {
    guard !data.isEmpty, data.count <= MacMarkdownImageSupport.maxByteCount,
      let directory = directoryURL,
      let url = fileURL(for: key)
    else {
      return
    }
    let shouldPrune = writeCounter.withLock { count -> Bool in
      count += 1
      if count >= pruneWriteInterval {
        count = 0
        return true
      }
      return false
    }
    Task.detached(priority: .background) {
      let fm = FileManager.default
      try? fm.createDirectory(at: directory, withIntermediateDirectories: true)
      try? data.write(to: url, options: .atomic)
      if shouldPrune {
        prune(in: directory)
      }
    }
  }

  private static func prune(in directory: URL) {
    let fm = FileManager.default
    let keys: [URLResourceKey] = [.contentModificationDateKey, .fileSizeKey, .isRegularFileKey]
    guard let urls = try? fm.contentsOfDirectory(
      at: directory,
      includingPropertiesForKeys: keys,
      options: [.skipsHiddenFiles]
    ) else {
      return
    }
    var entries: [(url: URL, date: Date, size: Int)] = []
    var totalBytes = 0
    for url in urls {
      guard let values = try? url.resourceValues(forKeys: Set(keys)),
        values.isRegularFile == true
      else { continue }
      let size = values.fileSize ?? 0
      totalBytes += size
      entries.append((url, values.contentModificationDate ?? .distantPast, size))
    }
    guard entries.count > maxFileCount || totalBytes > maxTotalBytes else { return }
    entries.sort { $0.date < $1.date }
    var remainingCount = entries.count
    for entry in entries {
      guard remainingCount > maxFileCount || totalBytes > maxTotalBytes else { break }
      try? fm.removeItem(at: entry.url)
      remainingCount -= 1
      totalBytes -= entry.size
    }
  }
}

nonisolated enum MacMarkdownImageSupport {
  static let maxByteCount = 20 * 1_024 * 1_024

  private final class RawByteCache: @unchecked Sendable {
    let storage: NSCache<NSString, NSData> = {
      let cache = NSCache<NSString, NSData>()
      cache.countLimit = 64
      cache.totalCostLimit = 48 * 1_024 * 1_024
      return cache
    }()
  }

  private static let rawByteCache = RawByteCache()

  static func hasDataImagePrefix(_ raw: String) -> Bool {
    raw.range(of: "data:image/", options: [.anchored, .caseInsensitive]) != nil
  }

  static func resolvedURL(from raw: String) -> URL? {
    let trimmed = raw.trimmingCharacters(in: .whitespacesAndNewlines)
    guard !trimmed.isEmpty else { return nil }
    if let direct = URL(string: trimmed) {
      return direct
    }
    if let encoded = trimmed.addingPercentEncoding(withAllowedCharacters: .urlFragmentAllowed),
      let fallback = URL(string: encoded)
    {
      return fallback
    }
    return nil
  }

  static func isSupportedURL(_ url: URL) -> Bool {
    if MacAnswerContentParser.isValidBrowsableURL(url) { return true }
    return hasDataImagePrefix(url.absoluteString)
  }

  static func cacheKey(for url: URL) -> String {
    let raw = url.absoluteString
    let keyPayload: Data
    if raw.utf8.count <= 2_048 {
      keyPayload = Data(raw.utf8)
    } else {
      let utf8 = raw.utf8
      let count = utf8.count
      var sample = Data()
      sample.reserveCapacity(800)
      sample.append(contentsOf: "\(count):".utf8)
      sample.append(contentsOf: utf8.prefix(256))
      let midStart = utf8.index(utf8.startIndex, offsetBy: max(0, (count / 2) - 128))
      let midEnd = utf8.index(midStart, offsetBy: min(256, count - (count / 2) + 128))
      sample.append(contentsOf: utf8[midStart..<midEnd])
      sample.append(contentsOf: utf8.suffix(256))
      keyPayload = sample
    }
    let digest = SHA256.hash(data: keyPayload)
      .prefix(16)
      .map { String(format: "%02x", $0) }
      .joined()
    return "mdimg::\(digest)"
  }

  static func cachedRawBytes(for key: String) -> Data? {
    rawByteCache.storage.object(forKey: key as NSString) as Data?
  }

  static func dataURIMetadata(for url: URL) -> (filename: String, mimeType: String)? {
    let raw = url.absoluteString
    guard hasDataImagePrefix(raw),
      let semicolon = raw.firstIndex(of: ";")
    else { return nil }
    let mimeType = String(raw[raw.index(raw.startIndex, offsetBy: 5)..<semicolon]).lowercased()
    let subtype = mimeType.split(separator: "/").last.map(String.init) ?? "png"
    let fileExtension = subtype == "jpeg" ? "jpg" : subtype
    return ("image.\(fileExtension)", mimeType)
  }

  static func decodeDataURI(_ url: URL) -> (data: Data, filename: String, mimeType: String)? {
    let raw = url.absoluteString
    guard let meta = dataURIMetadata(for: url),
      let semicolon = raw.firstIndex(of: ";")
    else { return nil }
    let payload = raw[raw.index(after: semicolon)...]
    guard payload.range(of: "base64,", options: [.anchored, .caseInsensitive]) != nil else {
      return nil
    }
    let encoded = String(payload.dropFirst("base64,".count))
    guard !encoded.isEmpty, encoded.count <= (maxByteCount * 4) / 3 + 4 else { return nil }
    guard let data = Data(base64Encoded: encoded, options: .ignoreUnknownCharacters),
      !data.isEmpty,
      data.count <= maxByteCount
    else { return nil }
    return (data, meta.filename, meta.mimeType)
  }

  static func metadata(for url: URL) -> (filename: String, mimeType: String) {
    if let dataMeta = dataURIMetadata(for: url) {
      return dataMeta
    }
    let allowed = CharacterSet.alphanumerics.union(CharacterSet(charactersIn: "-_. "))
    let rawName = url.lastPathComponent
      .components(separatedBy: allowed.inverted)
      .joined()
      .trimmingCharacters(in: .whitespacesAndNewlines)
    let filename: String
    if !rawName.isEmpty, rawName.contains(".") {
      filename = String(rawName.prefix(80))
    } else if !rawName.isEmpty {
      filename = "\(String(rawName.prefix(76))).jpg"
    } else {
      filename = "image.jpg"
    }
    let ext = (filename as NSString).pathExtension
    let mimeType = UTType(filenameExtension: ext)?.preferredMIMEType ?? "image/jpeg"
    return (filename, mimeType)
  }

  static func loadBytes(for url: URL) async -> (data: Data, filename: String, mimeType: String)? {
    guard isSupportedURL(url) else { return nil }
    let key = cacheKey(for: url)
    if let cached = cachedRawBytes(for: key) {
      let meta = metadata(for: url)
      return (cached, meta.filename, meta.mimeType)
    }

    let isDataURI = hasDataImagePrefix(url.absoluteString)
    let loaded = await MacMarkdownImageLoadCoordinator.shared.load(key: key) {
      if let cached = cachedRawBytes(for: key) {
        let meta = metadata(for: url)
        return MacLoadedMarkdownImage(data: cached, filename: meta.filename, mimeType: meta.mimeType)
      }

      if isDataURI {
        guard let decoded = decodeDataURI(url) else { return nil }
        rawByteCache.storage.setObject(
          decoded.data as NSData,
          forKey: key as NSString,
          cost: decoded.data.count
        )
        return MacLoadedMarkdownImage(
          data: decoded.data,
          filename: decoded.filename,
          mimeType: decoded.mimeType
        )
      }

      if let diskCached = MacMarkdownImageDiskCache.read(for: key) {
        rawByteCache.storage.setObject(
          diskCached as NSData,
          forKey: key as NSString,
          cost: diskCached.count
        )
        let meta = metadata(for: url)
        return MacLoadedMarkdownImage(data: diskCached, filename: meta.filename, mimeType: meta.mimeType)
      }

      guard MacAnswerContentParser.isValidBrowsableURL(url) else { return nil }
      var request = URLRequest(url: url)
      request.timeoutInterval = 20
      request.setValue(
        "image/avif,image/webp,image/apng,image/*,*/*;q=0.8",
        forHTTPHeaderField: "Accept"
      )
      request.setValue(
        "Mozilla/5.0 (Macintosh; Intel Mac OS X 15_0) AppleWebKit/605.1.15 (KHTML, like Gecko) BYOKchat/1.0",
        forHTTPHeaderField: "User-Agent"
      )
      guard let (data, response) = try? await URLSession.shared.data(for: request),
        let http = response as? HTTPURLResponse,
        (200..<300).contains(http.statusCode),
        !data.isEmpty,
        data.count <= maxByteCount
      else { return nil }

      if let contentType = http.value(forHTTPHeaderField: "Content-Type")?.lowercased(),
        contentType.hasPrefix("text/html")
      {
        return nil
      }

      rawByteCache.storage.setObject(data as NSData, forKey: key as NSString, cost: data.count)
      MacMarkdownImageDiskCache.write(data, for: key)
      let meta = metadata(for: url)
      return MacLoadedMarkdownImage(data: data, filename: meta.filename, mimeType: meta.mimeType)
    }

    guard let loaded else { return nil }
    return (loaded.data, loaded.filename, loaded.mimeType)
  }

  static func decodeCGImage(from data: Data, maxPixelSize: CGFloat?) async -> CGImage? {
    await Task.detached(priority: .utility) {
      guard let source = CGImageSourceCreateWithData(data as CFData, nil) else { return nil }
      if let maxPixelSize {
        let options: [CFString: Any] = [
          kCGImageSourceCreateThumbnailFromImageAlways: true,
          kCGImageSourceCreateThumbnailWithTransform: true,
          kCGImageSourceThumbnailMaxPixelSize: max(64, Int(maxPixelSize.rounded())),
          kCGImageSourceShouldCacheImmediately: true,
        ]
        if let thumb = CGImageSourceCreateThumbnailAtIndex(source, 0, options as CFDictionary) {
          return thumb
        }
      }
      return CGImageSourceCreateImageAtIndex(
        source,
        0,
        [kCGImageSourceShouldCacheImmediately: true] as CFDictionary
      )
    }.value
  }
}

// MARK: - Zoomable Image Sheet

struct MacZoomableImageSheet: View {
  let title: String
  let image: NSImage
  var rawData: Data? = nil

  @Environment(\.dismiss) private var dismiss
  @State private var zoomScale: CGFloat = 1.0
  @State private var statusBanner: String?
  @State private var statusBannerRevision = 0
  @State private var saveErrorMessage: String?

  var body: some View {
    VStack(spacing: 0) {
      HStack(spacing: 8) {
        Text(title)
          .font(.headline)
          .lineLimit(1)

        Spacer()

        zoomControls

        Divider()
          .frame(height: 16)

        Button("Save Image…", systemImage: "square.and.arrow.down") {
          saveImage()
        }
        .labelStyle(.iconOnly)
        .buttonStyle(MacIconButtonStyle())
        .help("Save image…")

        Button("Copy Image", systemImage: "doc.on.doc") {
          copyImage()
        }
        .labelStyle(.iconOnly)
        .buttonStyle(MacIconButtonStyle())
        .help("Copy image")

        ShareLink(
          item: Image(nsImage: image),
          preview: SharePreview(title, image: Image(nsImage: image))
        ) {
          Image(systemName: "square.and.arrow.up")
        }
        .buttonStyle(MacIconButtonStyle())
        .help("Share image")

        Button("Done") { dismiss() }
          .buttonStyle(MacActionButtonStyle(.secondary, size: .small))
          .keyboardShortcut(.cancelAction)
      }
      .padding(14)

      Divider()

      ZStack(alignment: .bottom) {
        MacZoomableImageCanvas(image: image, zoomScale: $zoomScale)
          .background(MacDesignTokens.Colors.canvas)

        if let statusBanner {
          Label(statusBanner, systemImage: "checkmark.circle.fill")
            .font(.subheadline.weight(.medium))
            .padding(.horizontal, 14)
            .padding(.vertical, 8)
            .background(MacDesignTokens.Colors.surface, in: Capsule())
            .overlay {
              Capsule()
                .stroke(MacDesignTokens.Colors.separator, lineWidth: 0.75)
            }
            .padding(.bottom, 18)
            .transition(.move(edge: .bottom).combined(with: .opacity))
        }
      }
      .animation(.easeInOut(duration: 0.18), value: statusBanner)
    }
    .frame(
      minWidth: MacDesignTokens.Sheet.previewMinWidth,
      idealWidth: MacDesignTokens.Sheet.previewIdealWidth,
      minHeight: MacDesignTokens.Sheet.previewMinHeight,
      idealHeight: MacDesignTokens.Sheet.previewIdealHeight
    )
    .task(id: statusBannerRevision) {
      guard statusBannerRevision > 0 else { return }
      try? await Task.sleep(for: .seconds(1.8))
      guard !Task.isCancelled else { return }
      statusBanner = nil
    }
    .alert(
      "Could Not Save Image",
      isPresented: Binding(
        get: { saveErrorMessage != nil },
        set: { if !$0 { saveErrorMessage = nil } }
      )
    ) {
      Button("OK", role: .cancel) { saveErrorMessage = nil }
    } message: {
      Text(saveErrorMessage ?? "Unknown error")
    }
  }

  private var zoomControls: some View {
    HStack(spacing: 4) {
      Button("Zoom Out", systemImage: "minus.magnifyingglass") {
        withAnimation(.easeOut(duration: 0.15)) {
          zoomScale = max(0.5, (zoomScale - 0.25).roundedToQuarter)
        }
      }
      .labelStyle(.iconOnly)
      .buttonStyle(MacIconButtonStyle())
      .help("Zoom out")
      .keyboardShortcut("-", modifiers: .command)

      Button {
        withAnimation(.easeOut(duration: 0.18)) {
          zoomScale = 1.0
        }
      } label: {
        Text("\(Int((zoomScale * 100).rounded()))%")
          .font(.system(size: 11, weight: .semibold, design: .monospaced))
          .frame(minWidth: 44)
      }
      .buttonStyle(MacSecondaryButtonStyle())
      .help("Reset zoom")
      .keyboardShortcut("0", modifiers: .command)

      Button("Zoom In", systemImage: "plus.magnifyingglass") {
        withAnimation(.easeOut(duration: 0.15)) {
          zoomScale = min(6.0, (zoomScale + 0.25).roundedToQuarter)
        }
      }
      .labelStyle(.iconOnly)
      .buttonStyle(MacIconButtonStyle())
      .help("Zoom in")
      .keyboardShortcut("+", modifiers: .command)
    }
  }

  private func copyImage() {
    NSPasteboard.general.clearContents()
    if NSPasteboard.general.writeObjects([image]) {
      showStatusBanner("Copied Image")
    }
  }

  private func saveImage() {
    let panel = NSSavePanel()
    panel.canCreateDirectories = true
    let ext = (title as NSString).pathExtension.lowercased()
    if let rawData, !rawData.isEmpty, let contentType = UTType(filenameExtension: ext),
      contentType.conforms(to: .image)
    {
      panel.allowedContentTypes = [contentType, .png]
      panel.nameFieldStringValue = title
    } else {
      panel.allowedContentTypes = [.png]
      let baseName = (title as NSString).deletingPathExtension
      panel.nameFieldStringValue = "\(baseName.isEmpty ? "image" : baseName).png"
    }

    guard panel.runModal() == .OK, let destination = panel.url else { return }
    do {
      let destinationExt = destination.pathExtension.lowercased()
      let payload: Data?
      if destinationExt == "png" {
        payload = MacMermaidDiagramSupport.pngData(from: image) ?? rawData
      } else {
        payload = rawData ?? MacMermaidDiagramSupport.pngData(from: image)
      }
      guard let payload else {
        throw CocoaError(.fileWriteUnknown)
      }
      try payload.write(to: destination, options: .atomic)
      showStatusBanner("Saved Image")
    } catch {
      saveErrorMessage = error.localizedDescription
    }
  }

  private func showStatusBanner(_ message: String) {
    statusBanner = message
    statusBannerRevision += 1
  }
}

private struct MacZoomableImageCanvas: View {
  let image: NSImage
  @Binding var zoomScale: CGFloat

  @State private var offset: CGSize = .zero
  @State private var dragStartOffset: CGSize = .zero
  @State private var pinchStartScale: CGFloat?

  var body: some View {
    GeometryReader { proxy in
      let canvasSize = proxy.size
      let effectiveScale = max(0.5, min(6.0, zoomScale))

      Image(nsImage: image)
        .resizable()
        .scaledToFit()
        .frame(maxWidth: max(1, canvasSize.width - 32), maxHeight: max(1, canvasSize.height - 32))
        .scaleEffect(effectiveScale)
        .offset(effectiveScale > 1.01 ? offset : .zero)
        .frame(width: canvasSize.width, height: canvasSize.height)
        .contentShape(Rectangle())
        .gesture(
          MagnifyGesture()
            .onChanged { value in
              let base = pinchStartScale ?? zoomScale
              if pinchStartScale == nil { pinchStartScale = base }
              let clamped = max(0.5, min(6.0, base * value.magnification))
              zoomScale = clamped
              if clamped <= 1.01 {
                offset = .zero
                dragStartOffset = .zero
              } else {
                offset = clampedOffset(offset, scale: clamped, canvasSize: canvasSize)
              }
            }
            .onEnded { _ in
              pinchStartScale = nil
              if zoomScale <= 1.01 {
                offset = .zero
                dragStartOffset = .zero
              } else {
                offset = clampedOffset(offset, scale: zoomScale, canvasSize: canvasSize)
                dragStartOffset = offset
              }
            }
        )
        .simultaneousGesture(
          DragGesture()
            .onChanged { value in
              guard zoomScale > 1.01 else { return }
              let proposed = CGSize(
                width: dragStartOffset.width + value.translation.width,
                height: dragStartOffset.height + value.translation.height
              )
              offset = clampedOffset(proposed, scale: zoomScale, canvasSize: canvasSize)
            }
            .onEnded { _ in
              guard zoomScale > 1.01 else {
                offset = .zero
                dragStartOffset = .zero
                return
              }
              dragStartOffset = offset
            }
        )
        .onTapGesture(count: 2) {
          withAnimation(.easeOut(duration: 0.2)) {
            if zoomScale > 1.05 {
              zoomScale = 1.0
              offset = .zero
              dragStartOffset = .zero
            } else {
              zoomScale = 2.5
            }
          }
        }
        .onChange(of: zoomScale) { _, newScale in
          if newScale <= 1.01 {
            offset = .zero
            dragStartOffset = .zero
          } else {
            offset = clampedOffset(offset, scale: newScale, canvasSize: canvasSize)
          }
        }
    }
    .clipped()
  }

  private func clampedOffset(
    _ proposed: CGSize,
    scale: CGFloat,
    canvasSize: CGSize
  ) -> CGSize {
    let maxX = max(0, (canvasSize.width * (scale - 1)) / 2 + 40)
    let maxY = max(0, (canvasSize.height * (scale - 1)) / 2 + 40)
    return CGSize(
      width: min(max(proposed.width, -maxX), maxX),
      height: min(max(proposed.height, -maxY), maxY)
    )
  }
}

private extension CGFloat {
  var roundedToQuarter: CGFloat {
    (self * 4).rounded() / 4
  }
}

// MARK: - Full-Screen Code & Artifact Preview Sheet

private struct MacHighlightedCodeText: View {
  private struct RenderKey: Equatable {
    let code: String
    let language: String?
    let isDark: Bool
    let fontSize: Int
  }

  let code: String
  let language: String?
  let colorScheme: ColorScheme
  var fontSize: CGFloat = 13
  var showLineNumbers: Bool = false
  var wrapped: Bool = false
  var accentColor: Color = .accentColor
  var textColor: Color = .primary
  var gutterColor: Color = .secondary

  @State private var highlighted: AttributedString?
  @State private var highlightedKey: RenderKey?

  var body: some View {
    let key = renderKey
    let resolvedSize = CGFloat(Int(fontSize.rounded()))
    let codeLineSpacing = round(resolvedSize * 0.30)
    let rawResolved = (highlightedKey == key ? highlighted : nil)
      ?? MacSyntaxHighlighting.shared.cached(
        code: code,
        language: language,
        isDark: colorScheme == .dark,
        fontSize: resolvedSize
      )
    let baseAttributed: AttributedString = rawResolved ?? {
      var plain = AttributedString(code)
      plain.font = .system(size: resolvedSize, design: .monospaced)
      plain.foregroundColor = textColor
      return plain
    }()

    let lines = code.split(separator: "\n", omittingEmptySubsequences: false)
    let gutterWidth = max(20, CGFloat(String(lines.count).count) * (resolvedSize * 0.65) + 4)
    let codeFont = Font.system(size: resolvedSize, design: .monospaced)

    Group {
      if showLineNumbers && wrapped {
        let attributedLines = splitAttributedLines(baseAttributed)
        VStack(alignment: .leading, spacing: codeLineSpacing) {
          ForEach(Array(attributedLines.enumerated()), id: \.offset) { idx, lineAttr in
            HStack(alignment: .top, spacing: 0) {
              Text("\(idx + 1)")
                .font(codeFont)
                .monospacedDigit()
                .foregroundStyle(gutterColor)
                .frame(width: gutterWidth, alignment: .trailing)
                .padding(.trailing, 14)
                .textSelection(.disabled)
              Text(lineAttr.characters.isEmpty ? AttributedString(" ") : lineAttr)
                .font(codeFont)
                .lineSpacing(codeLineSpacing)
                .fixedSize(horizontal: false, vertical: true)
                .frame(maxWidth: .infinity, alignment: .leading)
                .textSelection(.enabled)
            }
          }
        }
      } else if showLineNumbers {
        let gutter = (1...max(1, lines.count)).map(String.init).joined(separator: "\n")
        HStack(alignment: .top, spacing: 0) {
          Text(gutter)
            .font(codeFont)
            .monospacedDigit()
            .lineSpacing(codeLineSpacing)
            .multilineTextAlignment(.trailing)
            .foregroundStyle(gutterColor)
            .fixedSize(horizontal: true, vertical: true)
            .frame(minWidth: gutterWidth, alignment: .trailing)
            .padding(.trailing, 14)
            .textSelection(.disabled)

          Text(baseAttributed)
            .lineSpacing(codeLineSpacing)
            .fixedSize(horizontal: true, vertical: true)
            .textSelection(.enabled)
        }
      } else {
        Text(baseAttributed)
          .lineSpacing(codeLineSpacing)
          .fixedSize(horizontal: !wrapped, vertical: true)
          .textSelection(.enabled)
      }
    }
    .task(id: key) {
      if let cached = MacSyntaxHighlighting.shared.cached(
        code: code,
        language: language,
        isDark: colorScheme == .dark,
        fontSize: fontSize
      ) {
        highlighted = cached
        highlightedKey = key
        return
      }
      let rendered = await MacSyntaxHighlighting.shared.render(
        code: code,
        language: language,
        isDark: colorScheme == .dark,
        fontSize: fontSize
      )
      guard !Task.isCancelled else { return }
      highlighted = rendered
      highlightedKey = rendered != nil ? key : nil
    }
  }

  private var renderKey: RenderKey {
    RenderKey(
      code: code,
      language: language,
      isDark: colorScheme == .dark,
      fontSize: Int(fontSize.rounded())
    )
  }

  private func splitAttributedLines(_ source: AttributedString) -> [AttributedString] {
    var result: [AttributedString] = []
    var start = source.startIndex
    var cursor = start
    while cursor < source.endIndex {
      if source.characters[cursor] == "\n" {
        result.append(AttributedString(source[start..<cursor]))
        start = source.index(afterCharacter: cursor)
        cursor = start
      } else {
        cursor = source.index(afterCharacter: cursor)
      }
    }
    result.append(AttributedString(source[start..<source.endIndex]))
    return result
  }
}

private final class MacSyntaxHighlightStorage: @unchecked Sendable {
  struct CacheKey: Hashable, Sendable {
    let code: String
    let language: String?
    let isDark: Bool
    let fontSize: Int
  }

  private let lock = NSLock()
  private var cache: [CacheKey: AttributedString] = [:]
  private var order: [CacheKey] = []
  private let limit = 72

  func value(for key: CacheKey) -> AttributedString? {
    lock.lock()
    defer { lock.unlock() }
    return cache[key]
  }

  func insert(_ rendered: AttributedString, for key: CacheKey) {
    lock.lock()
    defer { lock.unlock() }
    if cache[key] == nil {
      order.append(key)
    }
    cache[key] = rendered
    if order.count > limit {
      cache.removeValue(forKey: order.removeFirst())
    }
  }
}

private actor MacSyntaxHighlighting {
  static let shared = MacSyntaxHighlighting()

  private nonisolated let storage = MacSyntaxHighlightStorage()
  private var highlighter: Highlighter?
  private var configuredTheme: String?
  private var configuredFontSize: Int?

  nonisolated func cached(
    code: String,
    language: String?,
    isDark: Bool,
    fontSize: CGFloat = 13
  ) -> AttributedString? {
    storage.value(
      for: MacSyntaxHighlightStorage.CacheKey(
        code: code,
        language: language,
        isDark: isDark,
        fontSize: Int(fontSize.rounded())
      )
    )
  }

  func render(
    code: String,
    language: String?,
    isDark: Bool,
    fontSize: CGFloat = 13
  ) -> AttributedString? {
    guard !Task.isCancelled else { return nil }
    let roundedSize = Int(fontSize.rounded())
    let key = MacSyntaxHighlightStorage.CacheKey(
      code: code,
      language: language,
      isDark: isDark,
      fontSize: roundedSize
    )
    if let cached = storage.value(for: key) { return cached }

    if highlighter == nil {
      highlighter = Highlighter()
    }
    guard let highlighter else { return nil }

    let themeName = isDark ? "github-dark" : "github"
    if configuredTheme != themeName || configuredFontSize != roundedSize {
      _ = highlighter.setTheme(
        themeName,
        withFont: "Menlo-Regular",
        ofSize: CGFloat(roundedSize)
      )
      configuredTheme = themeName
      configuredFontSize = roundedSize
    }

    guard !Task.isCancelled else { return nil }
    let normalizedLanguage = normalize(language)
    guard let value = highlighter.highlight(code, as: normalizedLanguage) else { return nil }

    let mutable = NSMutableAttributedString(attributedString: value)
    let fullRange = NSRange(location: 0, length: mutable.length)
    mutable.removeAttribute(.backgroundColor, range: fullRange)
    mutable.removeAttribute(.paragraphStyle, range: fullRange)
    applySystemMonospacedFont(to: mutable, size: CGFloat(roundedSize))
    if normalizedLanguage == "diff" {
      applyDiffLineTinting(to: mutable, isDark: isDark)
    }
    let rendered = AttributedString(mutable)
    storage.insert(rendered, for: key)
    return rendered
  }

  private func applySystemMonospacedFont(to attributed: NSMutableAttributedString, size: CGFloat) {
    let baseFont = NSFont.monospacedSystemFont(ofSize: size, weight: .regular)
    let boldFont = NSFont.monospacedSystemFont(ofSize: size, weight: .semibold)
    let italicDescriptor = baseFont.fontDescriptor.withSymbolicTraits(.italic)
    let italicFont = NSFont(descriptor: italicDescriptor, size: size) ?? baseFont
    let boldItalicDescriptor = boldFont.fontDescriptor.withSymbolicTraits(.italic)
    let boldItalicFont = NSFont(descriptor: boldItalicDescriptor, size: size) ?? boldFont

    let fullRange = NSRange(location: 0, length: attributed.length)
    attributed.enumerateAttribute(.font, in: fullRange, options: []) { value, range, _ in
      let traits = (value as? NSFont)?.fontDescriptor.symbolicTraits ?? []
      let isBold = traits.contains(.bold)
      let isItalic = traits.contains(.italic)
      let replacement: NSFont = switch (isBold, isItalic) {
      case (true, true): boldItalicFont
      case (true, false): boldFont
      case (false, true): italicFont
      case (false, false): baseFont
      }
      attributed.addAttribute(.font, value: replacement, range: range)
    }
  }

  private func applyDiffLineTinting(to attributed: NSMutableAttributedString, isDark: Bool) {
    let nsString = attributed.string as NSString
    var location = 0
    while location < nsString.length {
      let lineRange = nsString.lineRange(for: NSRange(location: location, length: 0))
      let line = nsString.substring(with: lineRange)
      if line.hasPrefix("+") && !line.hasPrefix("+++") {
        attributed.addAttribute(
          .backgroundColor,
          value: NSColor.systemGreen.withAlphaComponent(isDark ? 0.18 : 0.13),
          range: lineRange
        )
      } else if line.hasPrefix("-") && !line.hasPrefix("---") {
        attributed.addAttribute(
          .backgroundColor,
          value: NSColor.systemRed.withAlphaComponent(isDark ? 0.18 : 0.13),
          range: lineRange
        )
      } else if line.hasPrefix("@@") {
        attributed.addAttribute(
          .backgroundColor,
          value: NSColor.systemBlue.withAlphaComponent(isDark ? 0.15 : 0.09),
          range: lineRange
        )
      }
      location = lineRange.location + lineRange.length
    }
  }

  private func normalize(_ language: String?) -> String? {
    guard let value = language?.lowercased(), !value.isEmpty else { return nil }
    switch value {
    case "text", "txt", "plaintext", "plain": return nil
    case "js": return "javascript"
    case "ts": return "typescript"
    case "py": return "python"
    case "rb": return "ruby"
    case "sh", "shell", "zsh": return "bash"
    case "objc", "objective-c": return "objectivec"
    case "c++", "cplusplus": return "cpp"
    case "c#": return "csharp"
    case "html": return "xml"
    case "patch": return "diff"
    default: return value
    }
  }
}

struct MacFullScreenCodeView: View {
  let language: String?
  let content: String
  var fontSize: CGFloat = 13

  @Environment(\.dismiss) private var dismiss
  @Environment(\.colorScheme) private var colorScheme
  @Environment(\.macAppTheme) private var theme
  @AppStorage("byokchat.codeBlock.wordWrap") private var wordWrap = false
  @AppStorage("byokchat.codeBlock.showLineNumbers") private var showLineNumbers = true
  @State private var showPreview = false

  private var artifactKind: MacArtifactPreviewSupport.Kind? {
    MacArtifactPreviewSupport.kind(for: language, content: content)
  }

  var body: some View {
    VStack(spacing: 0) {
      HStack(spacing: 6) {
        Text(language?.uppercased() ?? "CODE")
          .font(.headline.monospaced())
          .foregroundStyle(theme.textPrimary)
        if showPreview, artifactKind != nil {
          Text("SANDBOXED PREVIEW")
            .font(.system(size: 10, weight: .semibold, design: .monospaced))
            .foregroundStyle(theme.accent)
        }
        Spacer()
        if artifactKind != nil {
          Button {
            withAnimation(.easeOut(duration: 0.16)) {
              showPreview.toggle()
            }
          } label: {
            Image(systemName: showPreview ? "chevron.left.forwardslash.chevron.right" : "eye")
              .foregroundStyle(showPreview ? theme.accent : theme.textMuted)
          }
          .buttonStyle(MacIconButtonStyle())
          .help(showPreview ? "Show code" : "Preview sandboxed artifact")
        }
        if !showPreview {
          Button {
            showLineNumbers.toggle()
          } label: {
            Image(systemName: "number")
              .foregroundStyle(showLineNumbers ? theme.accent : theme.textMuted)
          }
          .buttonStyle(MacIconButtonStyle())
          .help(showLineNumbers ? "Hide line numbers" : "Show line numbers")
          Button {
            wordWrap.toggle()
          } label: {
            Image(systemName: "arrow.turn.down.left")
              .foregroundStyle(wordWrap ? theme.accent : theme.textMuted)
          }
          .buttonStyle(MacIconButtonStyle())
          .help(wordWrap ? "Disable word wrap" : "Wrap long lines")
        }
        ShareLink(item: content) {
          Image(systemName: "square.and.arrow.up")
        }
        .buttonStyle(MacIconButtonStyle())
        .help("Share code")
        Button("Copy", systemImage: "doc.on.doc") {
          NSPasteboard.general.clearContents()
          NSPasteboard.general.setString(content, forType: .string)
        }
        .labelStyle(.iconOnly)
        .buttonStyle(MacIconButtonStyle())
        .help("Copy code")
        Button("Done") { dismiss() }
          .buttonStyle(MacActionButtonStyle(.secondary, size: .small))
          .keyboardShortcut(.cancelAction)
      }
      .padding(14)
      .background(theme.surface)

      Rectangle()
        .fill(theme.separator)
        .frame(height: 0.75)

      if showPreview, let artifactKind {
        MacSandboxedArtifactWebView(
          content: content,
          kind: artifactKind,
          isInline: false
        )
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(theme.canvas)
      } else {
        ScrollView(wordWrap ? [.vertical] : [.horizontal, .vertical]) {
          MacHighlightedCodeText(
            code: content,
            language: language,
            colorScheme: colorScheme,
            fontSize: fontSize,
            showLineNumbers: showLineNumbers,
            wrapped: wordWrap,
            accentColor: theme.accent,
            textColor: theme.textPrimary,
            gutterColor: theme.textMuted.opacity(0.38)
          )
          .frame(maxWidth: .infinity, alignment: .leading)
          .padding(18)
        }
        .background(theme.codeSurface)
      }
    }
    .frame(
      minWidth: MacDesignTokens.Sheet.previewMinWidth,
      idealWidth: MacDesignTokens.Sheet.previewIdealWidth,
      minHeight: MacDesignTokens.Sheet.previewMinHeight,
      idealHeight: MacDesignTokens.Sheet.previewIdealHeight
    )
  }
}

// MARK: - Mermaid Diagram Support & Full-Screen Sheet

enum MacMermaidDiagramSupport {
  enum CanvasRole {
    case inlineCard
    case fullScreen
  }

  struct Analysis: Equatable, Sendable {
    let renderSource: String
    let title: String?
    let kindLabel: String
    let displayTitle: String
    let unsupportedKindName: String?
    let isEmpty: Bool

    var headerLabel: String {
      if let title, !title.isEmpty {
        return "\(kindLabel) · \(title)"
      }
      return kindLabel
    }
  }

  private struct RenderedDiagramBitmap: Sendable {
    let cgImage: CGImage
    let pointSize: CGSize
  }

  static let defaultInlineHeight: CGFloat = 180
  static let minInlineHeight: CGFloat = 110
  static let maxInlineHeight: CGFloat = 420
  static let inlineVerticalPadding: CGFloat = 20

  private final class AnalysisCache: @unchecked Sendable {
    static let shared = AnalysisCache()

    private let lock = NSLock()
    private var values: [String: Analysis] = [:]
    private var order: [String] = []
    private let limit = 128

    func value(for source: String) -> Analysis? {
      lock.lock()
      defer { lock.unlock() }
      return values[source]
    }

    func insert(_ analysis: Analysis, for source: String) {
      lock.lock()
      defer { lock.unlock() }
      if values[source] == nil {
        order.append(source)
      }
      values[source] = analysis
      if order.count > limit {
        values.removeValue(forKey: order.removeFirst())
      }
    }
  }

  static func analyze(_ source: String) -> Analysis {
    if let cached = AnalysisCache.shared.value(for: source) {
      return cached
    }
    let (strippedSource, frontmatterTitle) = stripLeadingFrontmatter(from: source)
    let trimmed = strippedSource.trimmingCharacters(in: .whitespacesAndNewlines)
    let result: Analysis
    if trimmed.isEmpty {
      result = Analysis(
        renderSource: "",
        title: frontmatterTitle,
        kindLabel: "DIAGRAM",
        displayTitle: "Diagram",
        unsupportedKindName: nil,
        isEmpty: true
      )
    } else {
      let firstDirective = firstDiagramDirectiveLine(in: strippedSource)
      let firstToken = firstDirective?
        .split(whereSeparator: { $0.isWhitespace || $0 == ":" || $0 == "{" })
        .first
        .map { String($0).lowercased() } ?? ""

      let classification = classify(token: firstToken, line: firstDirective?.lowercased() ?? "")
      result = Analysis(
        renderSource: strippedSource,
        title: frontmatterTitle,
        kindLabel: classification.kindLabel,
        displayTitle: classification.displayTitle,
        unsupportedKindName: classification.unsupportedKindName,
        isEmpty: false
      )
    }
    AnalysisCache.shared.insert(result, for: source)
    return result
  }

  static func inlineHeight(for diagramBounds: CGRect, availableWidth: CGFloat) -> CGFloat {
    guard diagramBounds.width > 0, diagramBounds.height > 0 else {
      return defaultInlineHeight
    }
    let usableWidth = max(160, availableWidth)
    let fitScale = min(1.0, usableWidth / diagramBounds.width)
    let fittedHeight = ceil(diagramBounds.height * fitScale) + inlineVerticalPadding
    return min(max(fittedHeight, minInlineHeight), maxInlineHeight)
  }

  static func renderScale(
    for diagramSize: CGSize,
    desiredScale: CGFloat = 3.0,
    maxPixelDimension: CGFloat = 4096
  ) -> CGFloat {
    let safeDesired = max(1.0, min(desiredScale, 3.0))
    let maxDim = max(diagramSize.width, diagramSize.height)
    guard maxDim > 0 else { return safeDesired }
    return max(1.0, min(safeDesired, maxPixelDimension / maxDim))
  }

  @MainActor
  static func diagramTheme(
    colorScheme: ColorScheme,
    canvas: CanvasRole
  ) -> DiagramTheme {
    let palette = MacThemeFoundation.store
      .currentTheme(hasPro: MacPurchaseStore.manager.hasPro)
      .palette

    let canvasColor: Color
    let nodeSurfaceColor: Color

    switch (canvas, colorScheme) {
    case (.inlineCard, .dark):
      canvasColor = palette.surface
      nodeSurfaceColor = palette.codeSurface
    case (.inlineCard, _):
      canvasColor = palette.surface
      nodeSurfaceColor = palette.canvas
    case (.fullScreen, .dark):
      canvasColor = palette.canvas
      nodeSurfaceColor = palette.surface
    case (.fullScreen, _):
      canvasColor = palette.canvas
      nodeSurfaceColor = palette.codeSurface
    }

    return DiagramTheme(
      background: NSColor(canvasColor),
      foreground: NSColor(palette.textPrimary),
      line: nil,
      accent: NSColor(palette.accent),
      muted: NSColor(palette.textMuted),
      surface: NSColor(nodeSurfaceColor),
      border: NSColor(palette.separator)
    )
  }

  static func flippedBitmapTransform(pixelHeight: CGFloat, scale: CGFloat) -> CGAffineTransform {
    CGAffineTransform(translationX: 0, y: pixelHeight).scaledBy(x: scale, y: -scale)
  }

  @MainActor
  static func renderImage(
    source: String,
    theme: DiagramTheme,
    desiredScale: CGFloat = 3.0
  ) async throws -> NSImage? {
    let bitmap: RenderedDiagramBitmap? = try await Task.detached(priority: .userInitiated) {
      let positioned = try MermaidRenderer.layout(source)
      guard positioned.width.isFinite, positioned.height.isFinite else {
        return nil
      }
      let pointSize = CGSize(
        width: max(1, CGFloat(positioned.width)),
        height: max(1, CGFloat(positioned.height))
      )
      let scale = renderScale(for: pointSize, desiredScale: desiredScale)
      let pixelWidth = max(1, Int((pointSize.width * scale).rounded(.up)))
      let pixelHeight = max(1, Int((pointSize.height * scale).rounded(.up)))
      let bitmapInfo =
        CGImageAlphaInfo.premultipliedLast.rawValue | CGBitmapInfo.byteOrder32Big.rawValue
      guard let context = CGContext(
        data: nil,
        width: pixelWidth,
        height: pixelHeight,
        bitsPerComponent: 8,
        bytesPerRow: 0,
        space: CGColorSpaceCreateDeviceRGB(),
        bitmapInfo: bitmapInfo
      ) else {
        return nil
      }

      if !theme.transparent {
        context.setFillColor(theme.background.cgColor)
        context.fill(
          CGRect(x: 0, y: 0, width: CGFloat(pixelWidth), height: CGFloat(pixelHeight))
        )
      }

      context.concatenate(
        flippedBitmapTransform(pixelHeight: CGFloat(pixelHeight), scale: scale)
      )

      let renderer = DiagramRenderer(theme: theme)
      renderer.render(positioned, in: context, bounds: CGRect(origin: .zero, size: pointSize))

      guard let cgImage = context.makeImage() else {
        return nil
      }
      return RenderedDiagramBitmap(cgImage: cgImage, pointSize: pointSize)
    }.value

    guard let bitmap else { return nil }
    return NSImage(cgImage: bitmap.cgImage, size: bitmap.pointSize)
  }

  @MainActor
  static func pngData(from image: NSImage) -> Data? {
    var proposedRect = CGRect(origin: .zero, size: image.size)
    if let cgImage = image.cgImage(forProposedRect: &proposedRect, context: nil, hints: nil) {
      let rep = NSBitmapImageRep(cgImage: cgImage)
      return rep.representation(using: .png, properties: [:])
    }
    guard let tiff = image.tiffRepresentation,
      let rep = NSBitmapImageRep(data: tiff)
    else { return nil }
    return rep.representation(using: .png, properties: [:])
  }

  static func suggestedFilename(for title: String) -> String {
    let allowed = CharacterSet.alphanumerics.union(CharacterSet(charactersIn: "-_ "))
    let cleaned = title
      .components(separatedBy: allowed.inverted)
      .joined()
      .split(whereSeparator: \.isWhitespace)
      .joined(separator: "-")
    let base = cleaned.isEmpty ? "diagram" : String(cleaned.prefix(64))
    return "\(base).png"
  }

  private struct Classification {
    let kindLabel: String
    let displayTitle: String
    let unsupportedKindName: String?
  }

  private static func classify(token: String, line: String) -> Classification {
    if token == "graph" || token.hasPrefix("flowchart") {
      return Classification(kindLabel: "FLOWCHART", displayTitle: "Flowchart", unsupportedKindName: nil)
    }
    if token.hasPrefix("sequencediagram") {
      return Classification(
        kindLabel: "SEQUENCE",
        displayTitle: "Sequence Diagram",
        unsupportedKindName: nil
      )
    }
    if token.hasPrefix("statediagram") {
      return Classification(
        kindLabel: "STATE",
        displayTitle: "State Diagram",
        unsupportedKindName: nil
      )
    }
    if token.hasPrefix("classdiagram") {
      return Classification(
        kindLabel: "CLASS",
        displayTitle: "Class Diagram",
        unsupportedKindName: nil
      )
    }
    if token.hasPrefix("erdiagram") {
      return Classification(
        kindLabel: "ER DIAGRAM",
        displayTitle: "ER Diagram",
        unsupportedKindName: nil
      )
    }
    if token.hasPrefix("xychart") {
      return Classification(kindLabel: "XY CHART", displayTitle: "XY Chart", unsupportedKindName: nil)
    }

    switch token {
    case "pie":
      return Classification(kindLabel: "PIE CHART", displayTitle: "Pie Chart", unsupportedKindName: "Pie charts")
    case "gantt":
      return Classification(kindLabel: "GANTT", displayTitle: "Gantt Chart", unsupportedKindName: "Gantt charts")
    case "mindmap":
      return Classification(kindLabel: "MINDMAP", displayTitle: "Mindmap", unsupportedKindName: "Mindmaps")
    case "timeline":
      return Classification(kindLabel: "TIMELINE", displayTitle: "Timeline", unsupportedKindName: "Timelines")
    case "gitgraph":
      return Classification(kindLabel: "GIT GRAPH", displayTitle: "Git Graph", unsupportedKindName: "Git graphs")
    case "journey":
      return Classification(
        kindLabel: "JOURNEY",
        displayTitle: "User Journey",
        unsupportedKindName: "User journey diagrams"
      )
    case "quadrantchart":
      return Classification(
        kindLabel: "QUADRANT",
        displayTitle: "Quadrant Chart",
        unsupportedKindName: "Quadrant charts"
      )
    case "sankey", "sankey-beta":
      return Classification(
        kindLabel: "SANKEY",
        displayTitle: "Sankey Diagram",
        unsupportedKindName: "Sankey diagrams"
      )
    case "requirementdiagram":
      return Classification(
        kindLabel: "REQUIREMENT",
        displayTitle: "Requirement Diagram",
        unsupportedKindName: "Requirement diagrams"
      )
    case "block", "block-beta":
      return Classification(
        kindLabel: "BLOCK",
        displayTitle: "Block Diagram",
        unsupportedKindName: "Block diagrams"
      )
    case "architecture", "architecture-beta":
      return Classification(
        kindLabel: "ARCHITECTURE",
        displayTitle: "Architecture Diagram",
        unsupportedKindName: "Architecture diagrams"
      )
    case "kanban":
      return Classification(
        kindLabel: "KANBAN",
        displayTitle: "Kanban Board",
        unsupportedKindName: "Kanban boards"
      )
    case "packet", "packet-beta":
      return Classification(
        kindLabel: "PACKET",
        displayTitle: "Packet Diagram",
        unsupportedKindName: "Packet diagrams"
      )
    case "radar", "radar-beta":
      return Classification(
        kindLabel: "RADAR",
        displayTitle: "Radar Chart",
        unsupportedKindName: "Radar charts"
      )
    default:
      if token.hasPrefix("c4") || line.hasPrefix("c4") {
        return Classification(
          kindLabel: "C4 DIAGRAM",
          displayTitle: "C4 Diagram",
          unsupportedKindName: "C4 diagrams"
        )
      }
      return Classification(kindLabel: "DIAGRAM", displayTitle: "Diagram", unsupportedKindName: nil)
    }
  }

  private static func stripLeadingFrontmatter(from source: String) -> (String, String?) {
    let lines = source.components(separatedBy: .newlines)
    guard let firstNonEmptyIndex = lines.firstIndex(where: {
      !$0.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }) else {
      return (source, nil)
    }

    guard lines[firstNonEmptyIndex].trimmingCharacters(in: .whitespacesAndNewlines) == "---" else {
      return (source, nil)
    }

    var closingIndex: Int?
    var title: String?
    for index in (firstNonEmptyIndex + 1)..<lines.count {
      let trimmed = lines[index].trimmingCharacters(in: .whitespacesAndNewlines)
      if trimmed == "---" || trimmed == "..." {
        closingIndex = index
        break
      }
      if title == nil, trimmed.lowercased().hasPrefix("title:") {
        let rawTitle = String(trimmed.dropFirst(6)).trimmingCharacters(in: .whitespacesAndNewlines)
        let unquoted = stripMatchingQuotes(rawTitle)
        if !unquoted.isEmpty {
          title = unquoted
        }
      }
    }

    guard let closingIndex else {
      return (source, nil)
    }

    let remainder = lines[(closingIndex + 1)...].joined(separator: "\n")
    return (remainder, title)
  }

  private static func stripMatchingQuotes(_ value: String) -> String {
    guard value.count >= 2 else { return value }
    if (value.hasPrefix("\"") && value.hasSuffix("\""))
      || (value.hasPrefix("'") && value.hasSuffix("'"))
    {
      return String(value.dropFirst().dropLast()).trimmingCharacters(in: .whitespacesAndNewlines)
    }
    return value
  }

  private static func firstDiagramDirectiveLine(in source: String) -> String? {
    var inInitDirective = false
    for rawLine in source.components(separatedBy: .newlines) {
      let trimmed = rawLine.trimmingCharacters(in: .whitespacesAndNewlines)
      if trimmed.isEmpty { continue }
      if inInitDirective {
        if trimmed.contains("}%%") {
          inInitDirective = false
        }
        continue
      }
      if trimmed.hasPrefix("%%{") {
        if !trimmed.contains("}%%") {
          inInitDirective = true
        }
        continue
      }
      if trimmed.hasPrefix("%%") { continue }
      return trimmed
    }
    return nil
  }
}

struct MacFullScreenMermaidView: View {
  private enum ViewMode {
    case diagram
    case source
  }

  private struct RenderKey: Equatable {
    let source: String
    let themeID: String
    let isDark: Bool
    let scale: Int
  }

  let source: String
  let analysis: MacMermaidDiagramSupport.Analysis

  @Environment(\.dismiss) private var dismiss
  @Environment(\.colorScheme) private var colorScheme
  @Environment(\.displayScale) private var displayScale

  @State private var viewMode: ViewMode = .diagram
  @State private var renderedImage: NSImage?
  @State private var renderError: Error?
  @State private var isRendering = false
  @State private var zoomScale: CGFloat = 1.0
  @State private var statusBanner: String?
  @State private var statusBannerRevision = 0
  @State private var saveErrorMessage: String?
  @State private var showSharePopover = false

  private var title: String {
    if let title = analysis.title, !title.isEmpty {
      return title
    }
    return analysis.displayTitle
  }

  private var activeThemeID: String {
    MacThemeFoundation.store
      .currentTheme(hasPro: MacPurchaseStore.manager.hasPro)
      .id
      .rawValue
  }

  private var renderKey: RenderKey {
    RenderKey(
      source: analysis.renderSource,
      themeID: activeThemeID,
      isDark: colorScheme == .dark,
      scale: Int(max(displayScale, 3.0).rounded())
    )
  }

  var body: some View {
    VStack(spacing: 0) {
      toolbarBar

      Divider()

      ZStack(alignment: .bottom) {
        Group {
          if viewMode == .source {
            sourceView
          } else if let renderedImage {
            MacZoomableImageCanvas(image: renderedImage, zoomScale: $zoomScale)
          } else if let renderError {
            ContentUnavailableView {
              Label("Diagram Error", systemImage: "exclamationmark.triangle")
            } description: {
              Text(renderError.localizedDescription)
            } actions: {
              Button("View Mermaid Source") {
                viewMode = .source
              }
              .buttonStyle(MacActionButtonStyle(.primary))
            }
            .padding()
          } else if isRendering {
            VStack(spacing: 10) {
              ProgressView()
              Text("Preparing diagram…")
                .font(.caption)
                .foregroundStyle(.secondary)
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
          } else {
            MermaidDiagramView(
              source: analysis.renderSource,
              theme: MacMermaidDiagramSupport.diagramTheme(
                colorScheme: colorScheme,
                canvas: .fullScreen
              )
            )
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .padding(16)
          }
        }
        .background(MacDesignTokens.Colors.canvas)

        if let statusBanner {
          Label(statusBanner, systemImage: "checkmark.circle.fill")
            .font(.subheadline.weight(.medium))
            .padding(.horizontal, 14)
            .padding(.vertical, 8)
            .background(MacDesignTokens.Colors.surface, in: Capsule())
            .overlay {
              Capsule()
                .stroke(MacDesignTokens.Colors.separator, lineWidth: 0.75)
            }
            .padding(.bottom, 18)
            .transition(.move(edge: .bottom).combined(with: .opacity))
        }
      }
      .animation(.easeInOut(duration: 0.18), value: statusBanner)
    }
    .frame(
      minWidth: MacDesignTokens.Sheet.previewMinWidth,
      idealWidth: MacDesignTokens.Sheet.previewIdealWidth,
      minHeight: MacDesignTokens.Sheet.previewMinHeight,
      idealHeight: MacDesignTokens.Sheet.previewIdealHeight
    )
    .task(id: renderKey) {
      await renderDiagram()
    }
    .task(id: statusBannerRevision) {
      guard statusBannerRevision > 0 else { return }
      try? await Task.sleep(for: .seconds(1.8))
      guard !Task.isCancelled else { return }
      statusBanner = nil
    }
    .alert(
      "Could Not Save Image",
      isPresented: Binding(
        get: { saveErrorMessage != nil },
        set: { if !$0 { saveErrorMessage = nil } }
      )
    ) {
      Button("OK", role: .cancel) { saveErrorMessage = nil }
    } message: {
      Text(saveErrorMessage ?? "Unknown error")
    }
  }

  private var toolbarBar: some View {
    HStack(spacing: 8) {
      Label(title, systemImage: "point.3.connected.trianglepath.dotted")
        .font(.headline)
        .lineLimit(1)

      Spacer()

      if viewMode == .diagram, renderedImage != nil {
        HStack(spacing: 4) {
          Button("Zoom Out", systemImage: "minus.magnifyingglass") {
            withAnimation(.easeOut(duration: 0.15)) {
              zoomScale = max(0.5, (zoomScale - 0.25).roundedToQuarter)
            }
          }
          .labelStyle(.iconOnly)
          .buttonStyle(MacIconButtonStyle())
          .help("Zoom out")
          .keyboardShortcut("-", modifiers: .command)

          Button {
            withAnimation(.easeOut(duration: 0.18)) {
              zoomScale = 1.0
            }
          } label: {
            Text("\(Int((zoomScale * 100).rounded()))%")
              .font(.system(size: 11, weight: .semibold, design: .monospaced))
              .frame(minWidth: 44)
          }
          .buttonStyle(MacSecondaryButtonStyle())
          .help("Reset zoom")
          .keyboardShortcut("0", modifiers: .command)

          Button("Zoom In", systemImage: "plus.magnifyingglass") {
            withAnimation(.easeOut(duration: 0.15)) {
              zoomScale = min(6.0, (zoomScale + 0.25).roundedToQuarter)
            }
          }
          .labelStyle(.iconOnly)
          .buttonStyle(MacIconButtonStyle())
          .help("Zoom in")
          .keyboardShortcut("+", modifiers: .command)
        }

        Divider()
          .frame(height: 16)
      }

      Button(
        viewMode == .diagram ? "View Source" : "View Diagram",
        systemImage: viewMode == .diagram ? "chevron.left.forwardslash.chevron.right" : "eye"
      ) {
        withAnimation(.easeOut(duration: 0.18)) {
          viewMode = viewMode == .diagram ? .source : .diagram
        }
      }
      .labelStyle(.iconOnly)
      .buttonStyle(MacIconButtonStyle())
      .help(viewMode == .diagram ? "View Mermaid source" : "View rendered diagram")

      if viewMode == .diagram, let renderedImage {
        Button("Save Image…", systemImage: "square.and.arrow.down") {
          savePNG(renderedImage)
        }
        .labelStyle(.iconOnly)
        .buttonStyle(MacIconButtonStyle())
        .help("Save image…")
      }

      Button {
        showSharePopover.toggle()
      } label: {
        Image(systemName: "square.and.arrow.up")
          .font(.system(size: 12.5, weight: .semibold))
      }
      .buttonStyle(MacIconButtonStyle())
      .popover(isPresented: $showSharePopover, arrowEdge: .bottom) {
        MacThemedActionPopoverContainer(minWidth: 200) {
          if let renderedImage {
            ShareLink(
              item: Image(nsImage: renderedImage),
              preview: SharePreview(title, image: Image(nsImage: renderedImage))
            ) {
              MacThemedPopoverActionRowLabel(
                title: "Share Image",
                systemImage: "photo"
              )
            }
            .buttonStyle(.plain)
          }
          ShareLink(item: source) {
            MacThemedPopoverActionRowLabel(
              title: "Share Mermaid Source",
              systemImage: "doc.plaintext"
            )
          }
          .buttonStyle(.plain)
          MacThemedPopoverDivider()
          MacThemedPopoverActionRow(
            title: "Copy Mermaid Source",
            systemImage: "doc.on.doc"
          ) {
            showSharePopover = false
            NSPasteboard.general.clearContents()
            NSPasteboard.general.setString(source, forType: .string)
            showStatusBanner("Copied Mermaid Source")
          }
        }
        .presentationBackground(MacDesignTokens.Colors.surface)
      }
      .help("Share or copy diagram")
      .accessibilityLabel("Share or Copy Diagram")

      Button("Done") { dismiss() }
        .buttonStyle(MacActionButtonStyle(.secondary, size: .small))
        .keyboardShortcut(.cancelAction)
    }
    .padding(14)
  }

  private var sourceView: some View {
    ScrollView([.horizontal, .vertical]) {
      Text(source)
        .font(.system(size: 13.5, design: .monospaced))
        .textSelection(.enabled)
        .fixedSize(horizontal: true, vertical: true)
        .padding(20)
    }
    .frame(maxWidth: .infinity, maxHeight: .infinity)
  }

  private func renderDiagram() async {
    renderError = nil
    isRendering = true
    let diagramTheme = MacMermaidDiagramSupport.diagramTheme(
      colorScheme: colorScheme,
      canvas: .fullScreen
    )
    let desiredScale = max(displayScale, 3.0)
    do {
      let image = try await MacMermaidDiagramSupport.renderImage(
        source: analysis.renderSource,
        theme: diagramTheme,
        desiredScale: desiredScale
      )
      guard !Task.isCancelled else { return }
      renderedImage = image
      isRendering = false
    } catch {
      guard !Task.isCancelled else { return }
      renderedImage = nil
      renderError = error
      isRendering = false
    }
  }

  private func savePNG(_ image: NSImage) {
    let panel = NSSavePanel()
    panel.allowedContentTypes = [.png]
    panel.canCreateDirectories = true
    panel.nameFieldStringValue = MacMermaidDiagramSupport.suggestedFilename(for: title)
    guard panel.runModal() == .OK, let destination = panel.url else { return }
    do {
      guard let data = MacMermaidDiagramSupport.pngData(from: image) else {
        throw CocoaError(.fileWriteUnknown)
      }
      try data.write(to: destination, options: .atomic)
      showStatusBanner("Saved PNG Image")
    } catch {
      saveErrorMessage = error.localizedDescription
    }
  }

  private func showStatusBanner(_ message: String) {
    statusBanner = message
    statusBannerRevision += 1
  }
}
