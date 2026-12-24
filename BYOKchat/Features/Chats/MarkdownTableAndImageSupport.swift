import AppFoundation
import CryptoKit
import Foundation
import os
import SwiftUI
import UIKit
import UniformTypeIdentifiers

// MARK: - Full-Screen Markdown Table Sheet

private struct MarkdownTablePalette {
  let cardBackground: Color
  let headerRowBackground: Color
  let evenRowBackground: Color
  let oddRowBackground: Color
  let codeChipBackground: Color
  let headerDivider: Color
  let rowDivider: Color
  let columnDivider: Color

  init(theme: AppTheme, colorScheme: ColorScheme) {
    if colorScheme == .dark {
      cardBackground = theme.surfaceColor
      headerRowBackground = theme.elevatedSurfaceColor
      evenRowBackground = theme.surfaceColor
      oddRowBackground = theme.elevatedSurfaceColor.opacity(0.38)
      codeChipBackground = theme.backgroundColor.opacity(0.75)
      headerDivider = theme.borderColor
      rowDivider = theme.borderColor.opacity(0.62)
      columnDivider = theme.borderColor.opacity(0.36)
    } else {
      cardBackground = theme.elevatedSurfaceColor
      headerRowBackground = theme.backgroundColor.opacity(0.9)
      evenRowBackground = theme.elevatedSurfaceColor
      oddRowBackground = theme.backgroundColor.opacity(0.38)
      codeChipBackground = theme.backgroundColor
      headerDivider = theme.borderColor
      rowDivider = theme.borderColor.opacity(0.65)
      columnDivider = theme.borderColor.opacity(0.42)
    }
  }
}

private struct MarkdownTableGrid: View {
  let table: ParsedMarkdownTable
  let columnWidths: [CGFloat]
  let totalWidth: CGFloat
  let fontSize: CGFloat
  let palette: MarkdownTablePalette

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
          .frame(height: 1)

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
    .overlay {
      if columnWidths.count > 1 {
        HStack(spacing: 0) {
          ForEach(Array(columnWidths.dropLast().enumerated()), id: \.offset) { _, width in
            Color.clear.frame(width: max(0, width - 0.5))
            Rectangle()
              .fill(palette.columnDivider)
              .frame(width: 0.5)
          }
          Spacer(minLength: 0)
        }
        .allowsHitTesting(false)
      }
    }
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

        MarkdownTableCellView(
          text: cellText,
          alignment: alignment,
          isHeader: isHeader,
          fontSize: isHeader ? max(11.5, fontSize * 0.96) : fontSize,
          columnWidth: columnWidth,
          codeChipBackground: palette.codeChipBackground
        )
      }
    }
    .background(background)
  }
}

private struct MarkdownTableCellView: View {
  let text: String
  let alignment: MarkdownTableAlignment
  let isHeader: Bool
  let fontSize: CGFloat
  let columnWidth: CGFloat
  let codeChipBackground: Color

  @Environment(\.appFoundationTheme) private var theme

  private var textAlignment: TextAlignment {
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
      .padding(.horizontal, MarkdownTableLayout.cellHorizontalPadding)
      .padding(.vertical, MarkdownTableLayout.cellVerticalPadding)
      .frame(width: columnWidth, alignment: frameAlignment)
  }

  @ViewBuilder
  private var cellContent: some View {
    if text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
      Text(" ")
        .font(.system(size: fontSize, weight: isHeader ? .semibold : .regular))
        .accessibilityHidden(true)
    } else if let attributed = MarkdownTableCellFormatter.attributedString(
      for: text,
      fontSize: fontSize,
      isHeader: isHeader,
      accentColor: theme.accentColor,
      codeChipBackground: codeChipBackground
    ) {
      Text(attributed)
        .font(.system(size: fontSize, weight: isHeader ? .semibold : .regular))
        .monospacedDigit()
        .foregroundStyle(theme.primaryForegroundColor)
        .lineSpacing(2)
        .textSelection(.enabled)
        .tint(theme.accentColor)
    } else {
      Text(text)
        .font(.system(size: fontSize, weight: isHeader ? .semibold : .regular))
        .monospacedDigit()
        .foregroundStyle(theme.primaryForegroundColor)
        .lineSpacing(2)
        .textSelection(.enabled)
    }
  }
}

private enum MarkdownTableCellFormatter {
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
    accentColor: Color,
    codeChipBackground: Color
  ) -> AttributedString? {
    guard needsRichFormatting(text) else { return nil }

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
          size: max(11, fontSize * 0.88),
          weight: isBold ? .semibold : .regular,
          design: .monospaced
        )
        attributed[range].swiftUI.backgroundColor = codeChipBackground
      }
      if run.link != nil {
        attributed[range].swiftUI.foregroundColor = accentColor
      }
    }

    if text.contains("http://") || text.contains("https://"),
      let detector = try? NSDataDetector(types: NSTextCheckingResult.CheckingType.link.rawValue)
    {
      let plain = String(attributed.characters)
      let fullRange = NSRange(plain.startIndex..<plain.endIndex, in: plain)
      for match in detector.matches(in: plain, range: fullRange) {
        guard let url = match.url,
          AnswerContentParser.isValidBrowsableURL(url),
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

    return attributed
  }
}

struct FullScreenTableView: View {
  let table: ParsedMarkdownTable

  @Environment(\.dismiss) private var dismiss
  @Environment(\.appFoundationTheme) private var theme
  @Environment(\.colorScheme) private var colorScheme
  @ScaledMetric(relativeTo: .body) private var bodyFontSize: CGFloat = 16
  @State private var sheetWidth: CGFloat = 390
  @State private var isCopied = false
  @State private var copyFeedbackRevision = 0
  @State private var browserDestination: BrowserDestination?

  private var cellFontSize: CGFloat {
    max(12, bodyFontSize * 0.9)
  }

  var body: some View {
    let palette = MarkdownTablePalette(theme: theme, colorScheme: colorScheme)
    let metrics = MarkdownTableLayout.compute(
      for: table,
      availableWidth: max(320, sheetWidth - 32),
      fontSize: cellFontSize,
      fillsWidth: true,
      maxColumnWidthOverride: 320
    )

    NavigationStack {
      ScrollView([.horizontal, .vertical]) {
        MarkdownTableGrid(
          table: table,
          columnWidths: metrics.columnWidths,
          totalWidth: metrics.totalWidth,
          fontSize: cellFontSize,
          palette: palette
        )
        .background(palette.cardBackground)
        .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
        .overlay(
          RoundedRectangle(cornerRadius: 14, style: .continuous)
            .stroke(theme.borderColor, lineWidth: 0.75)
        )
        .padding(16)
      }
      .background(theme.backgroundColor.ignoresSafeArea())
      .onGeometryChange(for: CGFloat.self) { proxy in
        proxy.size.width
      } action: { newWidth in
        if newWidth > 1, abs(newWidth - sheetWidth) > 1 {
          sheetWidth = newWidth
        }
      }
      .navigationTitle(
        table.rows.isEmpty ? "Table" : "Table (\(table.columnCount) × \(table.rows.count))"
      )
      .navigationBarTitleDisplayMode(.inline)
      .toolbar {
        ToolbarItemGroup(placement: .topBarTrailing) {
          ShareLink(item: table.markdownText) {
            Image(systemName: "square.and.arrow.up")
          }
          Menu {
            Button("Copy as Markdown", systemImage: "doc.plaintext") {
              copyTable(table.markdownText)
            }
            Button("Copy for Spreadsheets", systemImage: "tablecells") {
              copyTable(table.tsvText)
            }
          } label: {
            Image(systemName: isCopied ? "checkmark" : "doc.on.doc")
          }
          .accessibilityLabel("Copy Table")

          Button("Done") { dismiss() }
        }
      }
      .environment(
        \.openURL,
        OpenURLAction { url in
          guard AnswerContentParser.isValidBrowsableURL(url) else {
            return .systemAction
          }
          browserDestination = BrowserDestination(url: url)
          return .handled
        }
      )
      .sheet(item: $browserDestination) { destination in
        InAppBrowserView(url: destination.url)
          .ignoresSafeArea()
      }
      .task(id: copyFeedbackRevision) {
        guard copyFeedbackRevision > 0 else { return }
        try? await Task.sleep(for: .seconds(1.4))
        guard !Task.isCancelled else { return }
        withAnimation(.snappy(duration: 0.2)) {
          isCopied = false
        }
      }
    }
  }

  private func copyTable(_ payload: String) {
    UIPasteboard.general.string = payload
    UIImpactFeedbackGenerator(style: .light).impactOccurred()
    withAnimation(.snappy(duration: 0.2)) {
      isCopied = true
    }
    copyFeedbackRevision += 1
  }
}

// MARK: - Inline Markdown Image Fetch & Cache Support

private struct IOSLoadedMarkdownImage: Sendable {
  let data: Data
  let filename: String
  let mimeType: String
}

private actor IOSMarkdownImageLoadCoordinator {
  static let shared = IOSMarkdownImageLoadCoordinator()

  private var inFlight: [String: Task<IOSLoadedMarkdownImage?, Never>] = [:]

  func load(
    key: String,
    operation: @escaping @Sendable () async -> IOSLoadedMarkdownImage?
  ) async -> IOSLoadedMarkdownImage? {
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

private nonisolated enum IOSMarkdownImageDiskCache {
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
    guard !data.isEmpty, data.count <= MarkdownImageSupport.maxByteCount,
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

nonisolated enum MarkdownImageSupport {
  static let maxByteCount = 20 * 1_024 * 1_024

  private struct RawByteCache: @unchecked Sendable {
    let storage: NSCache<NSString, NSData> = {
      let cache = NSCache<NSString, NSData>()
      cache.countLimit = 48
      cache.totalCostLimit = 24 * 1_024 * 1_024
      return cache
    }()
  }

  private static let rawByteCache = RawByteCache()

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
    if AnswerContentParser.isValidBrowsableURL(url) { return true }
    return url.absoluteString.lowercased().hasPrefix("data:image/")
  }

  static func cacheKey(for url: URL) -> String {
    let digest = SHA256.hash(data: Data(url.absoluteString.utf8))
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
    guard raw.lowercased().hasPrefix("data:image/"),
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
    guard payload.lowercased().hasPrefix("base64,") else { return nil }
    let encoded = String(payload.dropFirst("base64,".count))
    guard !encoded.isEmpty, encoded.count <= (maxByteCount * 4) / 3 + 4 else { return nil }
    guard let data = Data(base64Encoded: encoded, options: .ignoreUnknownCharacters),
      !data.isEmpty,
      data.count <= maxByteCount
    else {
      return nil
    }
    return (data, meta.filename, meta.mimeType)
  }

  static func metadata(for url: URL) -> (filename: String, mimeType: String) {
    if let dataMeta = dataURIMetadata(for: url) {
      return dataMeta
    }
    let filename = ResponseImageScanner.suggestedFilename(for: .url(url), fallbackIndex: 1)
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

    let isDataURI = url.absoluteString.lowercased().hasPrefix("data:image/")
    let loaded = await IOSMarkdownImageLoadCoordinator.shared.load(key: key) {
      if let cached = cachedRawBytes(for: key) {
        let meta = metadata(for: url)
        return IOSLoadedMarkdownImage(data: cached, filename: meta.filename, mimeType: meta.mimeType)
      }

      if isDataURI {
        guard let decoded = decodeDataURI(url) else { return nil }
        rawByteCache.storage.setObject(
          decoded.data as NSData,
          forKey: key as NSString,
          cost: decoded.data.count
        )
        return IOSLoadedMarkdownImage(
          data: decoded.data,
          filename: decoded.filename,
          mimeType: decoded.mimeType
        )
      }

      if let diskCached = IOSMarkdownImageDiskCache.read(for: key) {
        rawByteCache.storage.setObject(
          diskCached as NSData,
          forKey: key as NSString,
          cost: diskCached.count
        )
        let meta = metadata(for: url)
        return IOSLoadedMarkdownImage(data: diskCached, filename: meta.filename, mimeType: meta.mimeType)
      }

      guard AnswerContentParser.isValidBrowsableURL(url) else { return nil }
      var request = URLRequest(url: url)
      request.timeoutInterval = 20
      request.setValue(
        "image/avif,image/webp,image/apng,image/*,*/*;q=0.8",
        forHTTPHeaderField: "Accept"
      )
      request.setValue(
        "Mozilla/5.0 (iPhone; CPU iPhone OS 18_0 like Mac OS X) AppleWebKit/605.1.15 (KHTML, like Gecko) Mobile/15E148 BYOKchat/1.0",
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
      IOSMarkdownImageDiskCache.write(data, for: key)
      let meta = metadata(for: url)
      return IOSLoadedMarkdownImage(data: data, filename: meta.filename, mimeType: meta.mimeType)
    }

    guard let loaded else { return nil }
    return (loaded.data, loaded.filename, loaded.mimeType)
  }
}
