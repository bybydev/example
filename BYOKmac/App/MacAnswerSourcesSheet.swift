import AppKit
import CryptoKit
import SwiftUI

private actor MacSourceFaviconLoadCoordinator {
  static let shared = MacSourceFaviconLoadCoordinator()

  private var inFlight: [String: Task<Data?, Never>] = [:]

  func load(
    key: String,
    operation: @escaping @Sendable () async -> Data?
  ) async -> Data? {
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

@MainActor
private enum MacSourceFaviconMemoryCache {
  private static let storage: NSCache<NSString, NSImage> = {
    let cache = NSCache<NSString, NSImage>()
    cache.countLimit = 256
    return cache
  }()

  static func image(forHost rawHost: String) -> NSImage? {
    let host = MacSourceFaviconStore.normalizedHost(rawHost)
    guard !host.isEmpty else { return nil }
    return storage.object(forKey: host as NSString)
  }

  static func store(_ image: NSImage, forHost rawHost: String) {
    let host = MacSourceFaviconStore.normalizedHost(rawHost)
    guard !host.isEmpty else { return }
    storage.setObject(image, forKey: host as NSString)
  }
}

private nonisolated enum MacSourceFaviconStore {
  private static let maxDiskFiles = 400

  static func normalizedHost(_ rawHost: String) -> String {
    var host = rawHost.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
    if host.hasPrefix("www.") {
      host = String(host.dropFirst(4))
    }
    return host
  }

  private static func diskKey(for host: String) -> String {
    SHA256.hash(data: Data(host.utf8))
      .prefix(16)
      .map { String(format: "%02x", $0) }
      .joined()
  }

  private static var cacheDirectory: URL? {
    FileManager.default.urls(for: .cachesDirectory, in: .userDomainMask)
      .first?
      .appendingPathComponent("BYOKchat-Favicons", isDirectory: true)
  }

  private static func fileURL(for host: String) -> URL? {
    cacheDirectory?.appendingPathComponent("\(diskKey(for: host)).png", isDirectory: false)
  }

  static func loadImageData(forHost rawHost: String) async -> Data? {
    let host = normalizedHost(rawHost)
    guard !host.isEmpty, host.contains(".") else { return nil }

    return await MacSourceFaviconLoadCoordinator.shared.load(key: host) {
      if let fileURL = fileURL(for: host),
        let diskData = try? Data(contentsOf: fileURL),
        !diskData.isEmpty
      {
        return diskData
      }

      var components = URLComponents()
      components.scheme = "https"
      components.host = "www.google.com"
      components.path = "/s2/favicons"
      components.queryItems = [
        URLQueryItem(name: "domain", value: host),
        URLQueryItem(name: "sz", value: "64"),
      ]
      guard let url = components.url else { return nil }

      var request = URLRequest(url: url)
      request.timeoutInterval = 8
      guard let (bytes, response) = try? await URLSession.shared.data(for: request),
        let http = response as? HTTPURLResponse,
        (200..<300).contains(http.statusCode),
        !bytes.isEmpty,
        bytes.count <= 512 * 1_024
      else { return nil }

      if let contentType = http.value(forHTTPHeaderField: "Content-Type")?.lowercased(),
        contentType.hasPrefix("text/html")
      {
        return nil
      }

      if let directory = cacheDirectory, let targetURL = fileURL(for: host) {
        Task.detached(priority: .background) {
          let fm = FileManager.default
          try? fm.createDirectory(at: directory, withIntermediateDirectories: true)
          try? bytes.write(to: targetURL, options: .atomic)
          pruneDiskCacheIfNeeded(in: directory)
        }
      }
      return bytes
    }
  }

  private static func pruneDiskCacheIfNeeded(in directory: URL) {
    let fm = FileManager.default
    let keys: [URLResourceKey] = [.contentModificationDateKey, .isRegularFileKey]
    guard let urls = try? fm.contentsOfDirectory(
      at: directory,
      includingPropertiesForKeys: keys,
      options: [.skipsHiddenFiles]
    ), urls.count > maxDiskFiles else {
      return
    }
    let sorted = urls.compactMap { url -> (URL, Date)? in
      guard let values = try? url.resourceValues(forKeys: Set(keys)),
        values.isRegularFile == true
      else { return nil }
      return (url, values.contentModificationDate ?? .distantPast)
    }.sorted { $0.1 < $1.1 }

    let excess = sorted.count - maxDiskFiles
    guard excess > 0 else { return }
    for (url, _) in sorted.prefix(excess) {
      try? fm.removeItem(at: url)
    }
  }
}

private struct MacSourceFaviconView: View {
  let host: String
  let siteName: String
  var size: CGFloat = 18

  @Environment(\.macAppTheme) private var theme
  @Environment(\.colorScheme) private var colorScheme
  @State private var image: NSImage?

  init(host: String, siteName: String, size: CGFloat = 18) {
    self.host = host
    self.siteName = siteName
    self.size = size
    _image = State(initialValue: MacSourceFaviconMemoryCache.image(forHost: host))
  }

  private var monogramLetter: String {
    if let first = siteName.first(where: { $0.isLetter || $0.isNumber }) {
      return String(first).uppercased()
    }
    return "•"
  }

  private var monogramTint: Color {
    let palette: [Color] = [
      .blue, .indigo, .teal, .orange, .pink, .purple,
    ]
    let hash = host.lowercased().utf8.reduce(0) { ($0 &* 31) &+ Int($1) }
    return palette[abs(hash) % palette.count]
  }

  var body: some View {
    Group {
      if let image {
        Image(nsImage: image)
          .resizable()
          .interpolation(.high)
          .scaledToFill()
          .frame(width: size, height: size)
          .background(colorScheme == .dark ? Color.white.opacity(0.92) : Color.white)
          .clipShape(Circle())
          .overlay(
            Circle()
              .stroke(theme.separator.opacity(0.7), lineWidth: 0.5)
          )
      } else {
        Text(monogramLetter)
          .font(.system(size: max(9, size * 0.52), weight: .semibold, design: .rounded))
          .foregroundStyle(monogramTint)
          .frame(width: size, height: size)
          .background(monogramTint.opacity(colorScheme == .dark ? 0.2 : 0.12), in: Circle())
          .overlay(
            Circle()
              .stroke(monogramTint.opacity(0.24), lineWidth: 0.5)
          )
      }
    }
    .accessibilityHidden(true)
    .task(id: host) {
      if let cached = MacSourceFaviconMemoryCache.image(forHost: host) {
        image = cached
        return
      }
      guard let data = await MacSourceFaviconStore.loadImageData(forHost: host),
        !Task.isCancelled,
        let decoded = NSImage(data: data),
        decoded.size.width > 0,
        decoded.size.height > 0
      else { return }
      MacSourceFaviconMemoryCache.store(decoded, forHost: host)
      image = decoded
    }
  }
}

struct MacAnswerSourcesPopover: View {
  let sources: [MacAnswerSource]
  let onDismiss: () -> Void

  @Environment(\.macAppTheme) private var theme
  @State private var copiedSourceID: String?
  @State private var copiedAll = false
  @State private var copyFeedbackRevision = 0

  var body: some View {
    VStack(alignment: .leading, spacing: 0) {
      headerBar

      Rectangle()
        .fill(theme.separator.opacity(0.65))
        .frame(height: 0.5)

      if sources.count > 4 {
        ScrollView {
          sourceRows
        }
        .frame(maxHeight: 460)
      } else {
        sourceRows
      }
    }
    .frame(width: 404, alignment: .leading)
    .background(theme.surface)
    .task(id: copyFeedbackRevision) {
      guard copyFeedbackRevision > 0 else { return }
      try? await Task.sleep(for: .seconds(1.4))
      guard !Task.isCancelled else { return }
      withAnimation(.easeOut(duration: 0.16)) {
        copiedSourceID = nil
        copiedAll = false
      }
    }
  }

  private var headerBar: some View {
    HStack(spacing: 6) {
      Text("Sources")
        .font(.system(size: 13, weight: .semibold))
        .foregroundStyle(theme.textSecondary)

      if sources.count > 1 {
        Text("·")
          .font(.system(size: 12, weight: .medium))
          .foregroundStyle(theme.textMuted.opacity(0.6))

        Text("\(sources.count)")
          .font(.system(size: 12, weight: .medium))
          .monospacedDigit()
          .foregroundStyle(theme.textMuted)
      }

      Spacer(minLength: 8)

      if !sources.isEmpty {
        MacSourcesCopyAllButton(isCopied: copiedAll) {
          copyAllSources()
        }
      }

      Button(action: onDismiss) {
        Image(systemName: "xmark")
          .font(.system(size: 11, weight: .semibold))
          .foregroundStyle(theme.textMuted)
          .frame(width: 22, height: 22)
          .contentShape(Rectangle())
      }
      .buttonStyle(.plain)
      .keyboardShortcut(.cancelAction)
      .help("Close")
      .accessibilityLabel("Close")
    }
    .padding(.horizontal, 16)
    .padding(.vertical, 11)
  }

  private var sourceRows: some View {
    LazyVStack(alignment: .leading, spacing: 0) {
      ForEach(Array(sources.enumerated()), id: \.element.id) { index, source in
        MacAnswerSourcePopoverRow(
          index: index + 1,
          showIndex: sources.count > 1,
          source: source,
          isCopied: copiedSourceID == source.id,
          open: { openSource(source) },
          copy: { copySource(source) }
        )

        if index < sources.count - 1 {
          Rectangle()
            .fill(theme.separator.opacity(0.55))
            .frame(height: 0.5)
            .padding(.horizontal, 16)
        }
      }
    }
    .padding(.vertical, 4)
  }

  private func openSource(_ source: MacAnswerSource) {
    guard MacAnswerContentParser.isValidBrowsableURL(source.url) else { return }
    NSWorkspace.shared.open(source.url)
    onDismiss()
  }

  private func copySource(_ source: MacAnswerSource) {
    NSPasteboard.general.clearContents()
    NSPasteboard.general.setString(source.url.absoluteString, forType: .string)
    withAnimation(.easeOut(duration: 0.16)) {
      copiedAll = false
      copiedSourceID = source.id
    }
    copyFeedbackRevision += 1
  }

  private func copyAllSources() {
    let payload = sources.map(\.url.absoluteString).joined(separator: "\n")
    guard !payload.isEmpty else { return }
    NSPasteboard.general.clearContents()
    NSPasteboard.general.setString(payload, forType: .string)
    withAnimation(.easeOut(duration: 0.16)) {
      copiedSourceID = nil
      copiedAll = true
    }
    copyFeedbackRevision += 1
  }
}

private struct MacSourcesCopyAllButton: View {
  let isCopied: Bool
  let action: () -> Void

  @Environment(\.macAppTheme) private var theme
  @State private var isHovered = false

  var body: some View {
    Button(action: action) {
      HStack(spacing: 4) {
        Image(systemName: isCopied ? "checkmark" : "doc.on.doc")
          .font(.system(size: 10.5, weight: .semibold))
        Text(isCopied ? "Copied" : "Copy All")
          .font(.system(size: 11, weight: .medium))
      }
      .foregroundStyle(isCopied ? theme.accent : (isHovered ? theme.textPrimary : theme.textMuted))
      .padding(.horizontal, 7)
      .padding(.vertical, 3.5)
      .background(
        isHovered ? theme.selection.opacity(0.6) : Color.clear,
        in: RoundedRectangle(cornerRadius: MacDesignTokens.Radius.small, style: .continuous)
      )
      .contentShape(
        RoundedRectangle(cornerRadius: MacDesignTokens.Radius.small, style: .continuous)
      )
    }
    .buttonStyle(.plain)
    .onHover { isHovered = $0 }
    .animation(.easeOut(duration: MacDesignTokens.Control.interactionDuration), value: isHovered)
    .help("Copy all source URLs")
  }
}

private struct MacAnswerSourcePopoverRow: View {
  let index: Int
  let showIndex: Bool
  let source: MacAnswerSource
  let isCopied: Bool
  let open: () -> Void
  let copy: () -> Void

  @Environment(\.macAppTheme) private var theme
  @State private var isHovered = false

  private var trimmedSnippet: String? {
    let trimmed = source.snippet?.trimmingCharacters(in: .whitespacesAndNewlines)
    return (trimmed?.isEmpty == false) ? trimmed : nil
  }

  private var secondaryMetadata: String? {
    if let trimmedSnippet {
      return trimmedSnippet
    }
    if source.hasDistinctTitle {
      if let path = source.displayPath {
        return "\(source.host)\(path)"
      }
      return source.host
    }
    return source.displayPath
  }

  var body: some View {
    VStack(alignment: .leading, spacing: 5) {
      HStack(alignment: .center, spacing: 7) {
        MacSourceFaviconView(
          host: source.host,
          siteName: source.displaySiteName,
          size: 18
        )

        Text(source.displaySiteName)
          .font(.system(size: 12.5, weight: .medium))
          .foregroundStyle(theme.textPrimary.opacity(0.86))
          .lineLimit(1)

        if showIndex {
          Text("· \(index)")
            .font(.system(size: 11, weight: .medium, design: .rounded))
            .monospacedDigit()
            .foregroundStyle(theme.textMuted.opacity(0.7))
        }

        Spacer(minLength: 8)

        if isHovered || isCopied {
          Button(isCopied ? "Copied" : "Copy URL", systemImage: isCopied ? "checkmark" : "doc.on.doc") {
            copy()
          }
          .labelStyle(.iconOnly)
          .font(.system(size: 11, weight: .medium))
          .foregroundStyle(isCopied ? theme.accent : theme.textMuted)
          .frame(width: 22, height: 22)
          .contentShape(Rectangle())
          .buttonStyle(.plain)
          .help(isCopied ? "Copied URL" : "Copy URL")
        } else {
          Image(systemName: "arrow.up.right")
            .font(.system(size: 10, weight: .semibold))
            .foregroundStyle(theme.textMuted.opacity(0.45))
            .frame(width: 22, height: 22)
            .accessibilityHidden(true)
        }
      }

      Text(source.displayTitle)
        .font(.system(size: 13.5, weight: .medium))
        .foregroundStyle(theme.textPrimary)
        .lineSpacing(1.8)
        .lineLimit(3)
        .multilineTextAlignment(.leading)

      if let secondaryMetadata, !secondaryMetadata.isEmpty {
        Text(secondaryMetadata)
          .font(.system(size: 12))
          .foregroundStyle(theme.textMuted)
          .lineSpacing(1.5)
          .lineLimit(trimmedSnippet != nil ? 2 : 1)
          .truncationMode(trimmedSnippet != nil ? .tail : .middle)
          .multilineTextAlignment(.leading)
          .padding(.top, 1)
      }
    }
    .padding(.horizontal, 16)
    .padding(.vertical, 12)
    .frame(maxWidth: .infinity, alignment: .leading)
    .background(isHovered ? theme.selection.opacity(0.45) : Color.clear)
    .contentShape(Rectangle())
    .onTapGesture {
      open()
    }
    .help("Open \(source.url.absoluteString)")
    .onHover { isHovered = $0 }
    .animation(
      .easeOut(duration: MacDesignTokens.Control.interactionDuration),
      value: isHovered
    )
    .contextMenu {
      Button("Open in Browser", systemImage: "arrow.up.right") {
        open()
      }
      Button("Copy URL", systemImage: "doc.on.doc") {
        copy()
      }
    }
  }
}

struct MacInlineCitationChipsRow: View {
  let sources: [MacAnswerSource]

  @Environment(\.macAppTheme) private var theme
  @State private var showingAllPopover = false

  private static let maxVisibleChips = 4

  var body: some View {
    let visible = Array(sources.prefix(Self.maxVisibleChips))
    let overflowCount = max(0, sources.count - visible.count)

    HStack(spacing: 6) {
      ForEach(Array(visible.enumerated()), id: \.element.id) { index, source in
        MacInlineCitationChip(index: index + 1, source: source)
      }

      if overflowCount > 0 {
        Button {
          showingAllPopover.toggle()
        } label: {
          Text("+\(overflowCount) more")
            .font(.system(size: 11, weight: .medium))
            .foregroundStyle(showingAllPopover ? theme.textPrimary : theme.textMuted)
            .padding(.horizontal, 8)
            .frame(height: 24)
            .background(
              showingAllPopover ? theme.selection.opacity(0.65) : theme.surface,
              in: Capsule()
            )
            .overlay {
              Capsule()
                .stroke(theme.separator.opacity(0.75), lineWidth: 0.65)
            }
        }
        .buttonStyle(.plain)
        .popover(isPresented: $showingAllPopover, arrowEdge: .bottom) {
          MacAnswerSourcesPopover(sources: sources) {
            showingAllPopover = false
          }
          .presentationBackground(theme.surface)
        }
      }
    }
  }
}

private struct MacInlineCitationChip: View {
  let index: Int
  let source: MacAnswerSource

  @Environment(\.macAppTheme) private var theme
  @State private var isHovered = false

  var body: some View {
    Button {
      guard MacAnswerContentParser.isValidBrowsableURL(source.url) else { return }
      NSWorkspace.shared.open(source.url)
    } label: {
      HStack(spacing: 5) {
        Text("\(index)")
          .font(.system(size: 9.5, weight: .bold, design: .rounded))
          .monospacedDigit()
          .foregroundStyle(theme.accent)
          .frame(width: 15, height: 15)
          .background(theme.accent.opacity(0.14), in: Circle())

        Text(source.host)
          .font(.system(size: 11, weight: .medium))
          .foregroundStyle(isHovered ? theme.textPrimary : theme.textMuted)
          .lineLimit(1)
          .truncationMode(.tail)
      }
      .padding(.leading, 4)
      .padding(.trailing, 8)
      .frame(height: 24)
      .frame(maxWidth: 168)
      .background(
        isHovered ? theme.selection.opacity(0.65) : theme.surface,
        in: Capsule()
      )
      .overlay {
        Capsule()
          .stroke(
            isHovered ? theme.accent.opacity(0.45) : theme.separator.opacity(0.75),
            lineWidth: 0.65
          )
      }
      .contentShape(Capsule())
    }
    .buttonStyle(.plain)
    .onHover { isHovered = $0 }
    .animation(.easeOut(duration: MacDesignTokens.Control.interactionDuration), value: isHovered)
    .help(tooltipText)
  }

  private var tooltipText: String {
    if let snippet = source.snippet, !snippet.isEmpty {
      return "\(source.displayTitle) — \(snippet)"
    }
    return "\(source.displayTitle) (\(source.url.absoluteString))"
  }
}
