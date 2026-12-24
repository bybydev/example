import AppFoundation
import BeautifulMermaid
import CryptoKit
import Foundation
import Highlighter
import SafariServices
import SwiftUI
import UIKit

struct BrowserDestination: Identifiable, Equatable {
  let url: URL
  var id: String { url.absoluteString }
}

enum HighlightedCodeBlockSupport {
  static let collapsedLineLimit = 14
  static let collapsedCharacterLimit = 1_800

  struct Preview: Equatable, Sendable {
    let displayedContent: String
    let isLong: Bool
    let toggleLabel: String
  }

  static func preview(for content: String, isExpanded: Bool) -> Preview {
    let lines = content.split(separator: "\n", omittingEmptySubsequences: false)
    let exceedsLines = lines.count > collapsedLineLimit
    let exceedsCharacters = content.count > collapsedCharacterLimit
    let isLong = exceedsLines || exceedsCharacters

    let displayedContent: String
    if isLong, !isExpanded {
      let lineCapped = exceedsLines ? lines.prefix(collapsedLineLimit).joined(separator: "\n") : content
      let capped = lineCapped.count > collapsedCharacterLimit
        ? String(lineCapped.prefix(collapsedCharacterLimit))
        : lineCapped
      displayedContent = capped + "\n…"
    } else {
      displayedContent = content
    }

    let toggleLabel: String
    if isExpanded {
      toggleLabel = "Collapse code"
    } else if exceedsLines {
      toggleLabel = "Show all \(lines.count) lines"
    } else {
      toggleLabel = "Show full code"
    }

    return Preview(
      displayedContent: displayedContent,
      isLong: isLong,
      toggleLabel: toggleLabel
    )
  }
}

struct HighlightedCodeText: View {
  private struct RenderKey: Equatable {
    let code: String
    let language: String?
    let isDark: Bool
    let fontSize: Int
    let isComplete: Bool
  }

  let code: String
  let language: String?
  let colorScheme: ColorScheme
  let fontSize: CGFloat
  var isComplete: Bool = true
  var findQuery: String = ""
  var activeFindOccurrence: Int? = nil

  @State private var highlighted: AttributedString?
  @State private var highlightedKey: RenderKey?

  var body: some View {
    let hasFindMatches = !findQuery.isEmpty
      && ChatInChatFindSupport.containsMatch(in: code, query: findQuery)
    let activeRelativeY: CGFloat = {
      guard let activeFindOccurrence, hasFindMatches else { return 0.5 }
      return ChatInChatFindSupport.relativeVerticalOffset(
        forOccurrence: activeFindOccurrence,
        query: findQuery,
        in: code
      )
    }()
    Group {
      if let highlighted, highlightedKey == renderKey {
        if hasFindMatches {
          Text(
            ChatInChatFindSupport.applyHighlights(
              to: highlighted,
              query: findQuery,
              highlightColor: ChatInChatFindSupport.matchHighlightColor(for: colorScheme),
              activeColor: ChatInChatFindSupport.activeMatchHighlightColor(for: colorScheme),
              activeOccurrence: activeFindOccurrence
            )
          )
        } else {
          Text(highlighted)
        }
      } else if hasFindMatches {
        Text(
          ChatInChatFindSupport.applyHighlights(
            to: AttributedString(code),
            query: findQuery,
            highlightColor: ChatInChatFindSupport.matchHighlightColor(for: colorScheme),
            activeColor: ChatInChatFindSupport.activeMatchHighlightColor(for: colorScheme),
            activeOccurrence: activeFindOccurrence
          )
        )
        .font(.system(size: fontSize, design: .monospaced))
      } else {
        Text(code)
          .font(.system(size: fontSize, design: .monospaced))
      }
    }
    .lineSpacing(round(fontSize * 0.30))
    .fixedSize(horizontal: true, vertical: true)
    .textSelection(.enabled)
    .chatInChatFindScrollTarget(
      isActive: activeFindOccurrence != nil && hasFindMatches,
      relativeY: activeRelativeY
    )
    .task(id: renderKey) {
      guard isComplete else {
        highlighted = nil
        highlightedKey = nil
        return
      }
      let key = renderKey
      let rendered = await SyntaxHighlighting.shared.render(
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
      fontSize: Int(fontSize.rounded()),
      isComplete: isComplete
    )
  }
}

private actor SyntaxHighlighting {
  private struct CacheKey: Hashable, Sendable {
    let code: String
    let language: String?
    let isDark: Bool
    let fontSize: Int
  }

  static let shared = SyntaxHighlighting()

  private var highlighter: Highlighter?
  private var configuredTheme: String?
  private var configuredFontSize: Int?
  private var cache: [CacheKey: AttributedString] = [:]
  private var cacheOrder: [CacheKey] = []
  private let cacheLimit = 64

  func render(
    code: String,
    language: String?,
    isDark: Bool,
    fontSize: CGFloat = 14
  ) -> AttributedString? {
    guard !Task.isCancelled else { return nil }
    let roundedFontSize = max(11, min(32, Int(fontSize.rounded())))
    let key = CacheKey(code: code, language: language, isDark: isDark, fontSize: roundedFontSize)
    if let cached = cache[key] {
      return cached
    }

    if highlighter == nil {
      highlighter = Highlighter()
    }
    guard let highlighter else { return nil }

    let themeName = isDark ? "github-dark" : "github"
    if configuredTheme != themeName || configuredFontSize != roundedFontSize {
      _ = highlighter.setTheme(
        themeName,
        withFont: "Menlo-Regular",
        ofSize: CGFloat(roundedFontSize)
      )
      configuredTheme = themeName
      configuredFontSize = roundedFontSize
    }

    guard !Task.isCancelled else { return nil }
    let normalizedLanguage = normalize(language)
    guard let value = highlighter.highlight(code, as: normalizedLanguage) else {
      return nil
    }

    let mutable = NSMutableAttributedString(attributedString: value)
    let fullRange = NSRange(location: 0, length: mutable.length)
    mutable.removeAttribute(.backgroundColor, range: fullRange)
    mutable.removeAttribute(.paragraphStyle, range: fullRange)
    let rendered = AttributedString(mutable)

    cache[key] = rendered
    cacheOrder.append(key)
    if cacheOrder.count > cacheLimit {
      let evicted = cacheOrder.removeFirst()
      cache.removeValue(forKey: evicted)
    }

    return rendered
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
    default: return value
    }
  }
}

struct FullScreenCodeView: View {
  let language: String?
  let content: String

  @Environment(\.dismiss) private var dismiss
  @Environment(\.appFoundationTheme) private var theme
  @Environment(\.colorScheme) private var colorScheme
  @ScaledMetric(relativeTo: .callout) private var codeFontSize: CGFloat = 14

  var body: some View {
    NavigationStack {
      ScrollView([.horizontal, .vertical]) {
        HighlightedCodeText(
          code: content,
          language: language,
          colorScheme: colorScheme,
          fontSize: codeFontSize
        )
        .padding(20)
      }
      .background(theme.backgroundColor)
      .navigationTitle(language?.uppercased() ?? "Code")
      .navigationBarTitleDisplayMode(.inline)
      .toolbar {
        ToolbarItemGroup(placement: .topBarTrailing) {
          ShareLink(item: content) {
            Image(systemName: "square.and.arrow.up")
          }
          CopyButton(text: content, accessibilityTitle: "Copy Code", size: .toolbar)
          Button("Done") { dismiss() }
        }
      }
    }
  }
}

enum MermaidDiagramSupport {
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

  static let defaultInlineHeight: CGFloat = 180
  static let minInlineHeight: CGFloat = 110
  static let maxInlineHeight: CGFloat = 420
  static let inlineVerticalPadding: CGFloat = 20

  /// Analyzes Mermaid source to strip leading YAML frontmatter (which
  /// BeautifulMermaid 1.0.4 does not parse), extract an optional title,
  /// classify the diagram type, and flag unsupported Mermaid diagram types.
  static func analyze(_ source: String) -> Analysis {
    let (strippedSource, frontmatterTitle) = stripLeadingFrontmatter(from: source)
    let trimmed = strippedSource.trimmingCharacters(in: .whitespacesAndNewlines)
    guard !trimmed.isEmpty else {
      return Analysis(
        renderSource: "",
        title: frontmatterTitle,
        kindLabel: "DIAGRAM",
        displayTitle: "Diagram",
        unsupportedKindName: nil,
        isEmpty: true
      )
    }

    let firstDirective = firstDiagramDirectiveLine(in: strippedSource)
    let firstToken = firstDirective?
      .split(whereSeparator: { $0.isWhitespace || $0 == ":" || $0 == "{" })
      .first
      .map { String($0).lowercased() } ?? ""

    let classification = classify(token: firstToken, line: firstDirective?.lowercased() ?? "")
    return Analysis(
      renderSource: strippedSource,
      title: frontmatterTitle,
      kindLabel: classification.kindLabel,
      displayTitle: classification.displayTitle,
      unsupportedKindName: classification.unsupportedKindName,
      isEmpty: false
    )
  }

  /// Computes a proportional height for the inline diagram card after fitting
  /// `diagramBounds` into `availableWidth`, avoiding large vertical dead space
  /// on wide horizontal diagrams while keeping tall diagrams compact.
  static func inlineHeight(for diagramBounds: CGRect, availableWidth: CGFloat) -> CGFloat {
    guard diagramBounds.width > 0, diagramBounds.height > 0 else {
      return defaultInlineHeight
    }
    let usableWidth = max(160, availableWidth)
    let fitScale = min(1.0, usableWidth / diagramBounds.width)
    let fittedHeight = ceil(diagramBounds.height * fitScale) + inlineVerticalPadding
    return min(max(fittedHeight, minInlineHeight), maxInlineHeight)
  }

  /// Computes a crisp Retina scale factor capped so huge diagrams never
  /// allocate an oversized bitmap (>4096 px on the longest side).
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

  /// Builds a `DiagramTheme` matched to the active BYOKchat theme so diagrams
  /// blend seamlessly into all 10 Dark and Light palettes.
  @MainActor
  static func diagramTheme(
    from theme: AppTheme,
    colorScheme: ColorScheme,
    canvas: CanvasRole
  ) -> DiagramTheme {
    let canvasColor: Color
    let nodeSurfaceColor: Color

    switch (canvas, colorScheme) {
    case (.inlineCard, .dark):
      canvasColor = theme.surfaceColor
      nodeSurfaceColor = theme.elevatedSurfaceColor
    case (.inlineCard, _):
      canvasColor = theme.surfaceColor
      nodeSurfaceColor = theme.backgroundColor
    case (.fullScreen, .dark):
      canvasColor = theme.backgroundColor
      nodeSurfaceColor = theme.surfaceColor
    case (.fullScreen, _):
      canvasColor = theme.backgroundColor
      nodeSurfaceColor = theme.elevatedSurfaceColor
    }

    return DiagramTheme(
      background: UIColor(canvasColor),
      foreground: UIColor(theme.primaryForegroundColor),
      line: nil,
      accent: UIColor(theme.accentColor),
      muted: UIColor(theme.secondaryForegroundColor),
      surface: UIColor(nodeSurfaceColor),
      border: UIColor(theme.borderColor)
    )
  }

  static func renderImage(
    source: String,
    theme: DiagramTheme,
    desiredScale: CGFloat = 3.0
  ) async throws -> UIImage? {
    try await Task.detached(priority: .userInitiated) {
      let positioned = try MermaidRenderer.layout(source)
      let scale = renderScale(
        for: CGSize(width: positioned.width, height: positioned.height),
        desiredScale: desiredScale
      )
      let renderer = MermaidImageRenderer(theme: theme)
      return renderer.renderImage(from: positioned, scale: scale)
    }.value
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

    // Known Mermaid diagram types not supported by BeautifulMermaid 1.0.4.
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

struct FullScreenMermaidView: View {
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
  let analysis: MermaidDiagramSupport.Analysis

  @Environment(\.dismiss) private var dismiss
  @Environment(\.appFoundationTheme) private var theme
  @Environment(\.colorScheme) private var colorScheme
  @Environment(\.displayScale) private var displayScale
  @Environment(\.openURL) private var openURL
  @ScaledMetric(relativeTo: .callout) private var sourceFontSize: CGFloat = 14

  @State private var viewMode: ViewMode = .diagram
  @State private var renderedImage: UIImage?
  @State private var renderError: Error?
  @State private var isRendering = false
  @State private var isSavingToPhotos = false
  @State private var statusBanner: String?
  @State private var statusBannerRevision = 0
  @State private var saveErrorMessage: String?
  @State private var isPhotoPermissionDenied = false

  private var navigationTitle: String {
    if let title = analysis.title, !title.isEmpty {
      return title
    }
    return analysis.displayTitle
  }

  private var renderKey: RenderKey {
    RenderKey(
      source: analysis.renderSource,
      themeID: theme.id,
      isDark: colorScheme == .dark,
      scale: Int(max(displayScale, 3.0).rounded())
    )
  }

  var body: some View {
    NavigationStack {
      ZStack(alignment: .bottom) {
        Group {
          if viewMode == .source {
            sourceView
          } else if let renderedImage {
            ZoomableImageView(image: renderedImage)
              .ignoresSafeArea(edges: .bottom)
          } else if let renderError {
            ContentUnavailableView {
              Label("Diagram Error", systemImage: "exclamationmark.triangle")
            } description: {
              Text(renderError.localizedDescription)
            } actions: {
              Button("View Mermaid Source") {
                viewMode = .source
              }
              .buttonStyle(.borderedProminent)
              .tint(theme.accentColor)
            }
            .padding()
          } else if isRendering {
            VStack(spacing: 10) {
              ProgressView()
              Text("Preparing diagram…")
                .font(.caption)
                .foregroundStyle(theme.secondaryForegroundColor)
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
          } else {
            MermaidDiagramView(
              source: analysis.renderSource,
              theme: MermaidDiagramSupport.diagramTheme(
                from: theme,
                colorScheme: colorScheme,
                canvas: .fullScreen
              )
            )
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .padding(16)
          }
        }

        if let statusBanner {
          Label(statusBanner, systemImage: "checkmark.circle.fill")
            .font(.subheadline.weight(.medium))
            .foregroundStyle(theme.primaryForegroundColor)
            .padding(.horizontal, 14)
            .padding(.vertical, 9)
            .background(theme.elevatedSurfaceColor, in: Capsule())
            .overlay(Capsule().stroke(theme.borderColor, lineWidth: 0.75))
            .shadow(color: theme.appearance.shadow.color.opacity(0.35), radius: 8, y: 3)
            .padding(.bottom, 24)
            .transition(.move(edge: .bottom).combined(with: .opacity))
        }
      }
      .animation(.easeInOut(duration: 0.2), value: statusBanner)
      .background(theme.backgroundColor.ignoresSafeArea())
      .navigationTitle(navigationTitle)
      .navigationBarTitleDisplayMode(.inline)
      .toolbar {
        ToolbarItem(placement: .cancellationAction) {
          Button("Close", systemImage: "xmark") {
            dismiss()
          }
          .labelStyle(.iconOnly)
        }

        ToolbarItemGroup(placement: .primaryAction) {
          Button(
            viewMode == .diagram ? "View Source" : "View Diagram",
            systemImage: viewMode == .diagram ? "chevron.left.forwardslash.chevron.right" : "eye"
          ) {
            withAnimation(.snappy(duration: 0.2)) {
              viewMode = viewMode == .diagram ? .source : .diagram
            }
          }
          .labelStyle(.iconOnly)
          .accessibilityLabel(viewMode == .diagram ? "View Mermaid Source" : "View Rendered Diagram")

          if viewMode == .source {
            CopyButton(text: source, accessibilityTitle: "Copy Mermaid Source", size: .toolbar)
          } else if let renderedImage {
            if isSavingToPhotos {
              ProgressView()
                .controlSize(.small)
                .accessibilityLabel("Saving to Photos")
            } else {
              Button(
                "Save to Photos",
                systemImage: statusBanner == "Saved to Photos" ? "checkmark" : "square.and.arrow.down"
              ) {
                Task { await saveToPhotos(renderedImage) }
              }
              .labelStyle(.iconOnly)
              .accessibilityLabel("Save Diagram to Photos")
            }
          }

          Menu {
            if let renderedImage {
              ShareLink(
                item: Image(uiImage: renderedImage),
                preview: SharePreview(navigationTitle, image: Image(uiImage: renderedImage))
              ) {
                Label("Share Image", systemImage: "photo")
              }
            }
            ShareLink(item: source) {
              Label("Share Mermaid Source", systemImage: "doc.plaintext")
            }
            Button("Copy Mermaid Source", systemImage: "doc.on.doc") {
              UIPasteboard.general.string = source
              UIImpactFeedbackGenerator(style: .light).impactOccurred()
              showStatusBanner("Copied Mermaid Source")
            }
          } label: {
            Image(systemName: "square.and.arrow.up")
          }
          .accessibilityLabel("Share or Copy Diagram")
        }
      }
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
          set: {
            if !$0 {
              saveErrorMessage = nil
              isPhotoPermissionDenied = false
            }
          }
        )
      ) {
        if isPhotoPermissionDenied,
          let settingsURL = URL(string: UIApplication.openSettingsURLString)
        {
          Button("Open Settings") {
            saveErrorMessage = nil
            isPhotoPermissionDenied = false
            openURL(settingsURL)
          }
        }
        Button("OK", role: .cancel) {
          saveErrorMessage = nil
          isPhotoPermissionDenied = false
        }
      } message: {
        Text(saveErrorMessage ?? "Unknown error")
      }
    }
    .tint(theme.accentColor)
  }

  private var sourceView: some View {
    ScrollView([.horizontal, .vertical]) {
      Text(source)
        .font(.system(size: sourceFontSize, design: .monospaced))
        .foregroundStyle(theme.primaryForegroundColor)
        .textSelection(.enabled)
        .fixedSize(horizontal: true, vertical: true)
        .padding(20)
    }
    .frame(maxWidth: .infinity, maxHeight: .infinity)
  }

  private func renderDiagram() async {
    renderError = nil
    isRendering = true
    let diagramTheme = MermaidDiagramSupport.diagramTheme(
      from: theme,
      colorScheme: colorScheme,
      canvas: .fullScreen
    )
    let desiredScale = max(displayScale, 3.0)
    do {
      let image = try await MermaidDiagramSupport.renderImage(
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

  private func saveToPhotos(_ image: UIImage) async {
    guard !isSavingToPhotos else { return }
    isSavingToPhotos = true
    do {
      try await LibraryPhotoWriter.save(image)
      isSavingToPhotos = false
      showStatusBanner("Saved to Photos")
    } catch {
      isSavingToPhotos = false
      isPhotoPermissionDenied = (error as? LibraryPhotoWriteError) == .permissionDenied
      saveErrorMessage = error.localizedDescription
    }
  }

  private func showStatusBanner(_ message: String) {
    statusBanner = message
    statusBannerRevision += 1
  }
}

// MARK: - Source Favicons & Editorial Sources Sheet

private actor IOSSourceFaviconLoadCoordinator {
  static let shared = IOSSourceFaviconLoadCoordinator()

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
private enum IOSSourceFaviconMemoryCache {
  private static let storage: NSCache<NSString, UIImage> = {
    let cache = NSCache<NSString, UIImage>()
    cache.countLimit = 256
    return cache
  }()

  static func image(forHost rawHost: String) -> UIImage? {
    let host = IOSSourceFaviconStore.normalizedHost(rawHost)
    guard !host.isEmpty else { return nil }
    return storage.object(forKey: host as NSString)
  }

  static func store(_ image: UIImage, forHost rawHost: String) {
    let host = IOSSourceFaviconStore.normalizedHost(rawHost)
    guard !host.isEmpty else { return }
    storage.setObject(image, forKey: host as NSString)
  }
}

private nonisolated enum IOSSourceFaviconStore {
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

    return await IOSSourceFaviconLoadCoordinator.shared.load(key: host) {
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

private struct SourceFaviconView: View {
  let host: String
  let siteName: String
  var size: CGFloat = 20

  @Environment(\.appFoundationTheme) private var theme
  @Environment(\.colorScheme) private var colorScheme
  @State private var image: UIImage?

  init(host: String, siteName: String, size: CGFloat = 20) {
    self.host = host
    self.siteName = siteName
    self.size = size
    _image = State(initialValue: IOSSourceFaviconMemoryCache.image(forHost: host))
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
        Image(uiImage: image)
          .resizable()
          .interpolation(.high)
          .scaledToFill()
          .frame(width: size, height: size)
          .background(colorScheme == .dark ? Color.white.opacity(0.92) : Color.white)
          .clipShape(Circle())
          .overlay(
            Circle()
              .stroke(theme.borderColor.opacity(0.65), lineWidth: 0.5)
          )
      } else {
        Text(monogramLetter)
          .font(.system(size: max(9.5, size * 0.52), weight: .semibold, design: .rounded))
          .foregroundStyle(monogramTint)
          .frame(width: size, height: size)
          .background(monogramTint.opacity(colorScheme == .dark ? 0.2 : 0.12), in: Circle())
          .overlay(
            Circle()
              .stroke(monogramTint.opacity(0.22), lineWidth: 0.5)
          )
      }
    }
    .accessibilityHidden(true)
    .task(id: host) {
      if let cached = IOSSourceFaviconMemoryCache.image(forHost: host) {
        image = cached
        return
      }
      guard let data = await IOSSourceFaviconStore.loadImageData(forHost: host),
        !Task.isCancelled,
        let decoded = UIImage(data: data),
        decoded.size.width > 0,
        decoded.size.height > 0
      else { return }
      IOSSourceFaviconMemoryCache.store(decoded, forHost: host)
      image = decoded
    }
  }
}

struct AnswerSourcesSheet: View {
  let sources: [AnswerSource]
  var title: String = "Sources"

  @Environment(\.appFoundationTheme) private var theme
  @Environment(\.dismiss) private var dismiss
  @State private var browserDestination: BrowserDestination?
  @State private var copiedAll = false
  @State private var copyFeedbackRevision = 0

  var body: some View {
    VStack(alignment: .leading, spacing: 0) {
      HStack(alignment: .center, spacing: 12) {
        Text(title)
          .font(.system(size: 15.5, weight: .semibold))
          .foregroundStyle(theme.secondaryForegroundColor)

        Spacer(minLength: 8)

        if !sources.isEmpty {
          Button {
            copyAllURLs()
          } label: {
            Image(systemName: copiedAll ? "checkmark" : "doc.on.doc")
              .font(.system(size: 13.5, weight: .medium))
              .foregroundStyle(copiedAll ? theme.accentColor : theme.secondaryForegroundColor)
              .frame(width: 30, height: 30)
              .contentShape(Rectangle())
          }
          .buttonStyle(.plain)
          .accessibilityLabel("Copy all source links")
        }

        Button {
          dismiss()
        } label: {
          Image(systemName: "xmark")
            .font(.system(size: 13, weight: .semibold))
            .foregroundStyle(theme.secondaryForegroundColor)
            .frame(width: 30, height: 30)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel("Close")
      }
      .padding(.horizontal, 20)
      .padding(.top, 18)
      .padding(.bottom, 10)

      Rectangle()
        .fill(theme.borderColor.opacity(0.55))
        .frame(height: 0.5)

      ScrollView {
        LazyVStack(alignment: .leading, spacing: 0) {
          ForEach(Array(sources.enumerated()), id: \.element.id) { index, source in
            sourceRow(source, index: index)

            if index < sources.count - 1 {
              Rectangle()
                .fill(theme.borderColor.opacity(0.5))
                .frame(height: 0.5)
                .padding(.horizontal, 20)
            }
          }
        }
        .padding(.bottom, 20)
      }
    }
    .background(theme.backgroundColor.ignoresSafeArea())
    .presentationDetents([.medium, .large])
    .presentationDragIndicator(.visible)
    .sheet(item: $browserDestination) { destination in
      InAppBrowserView(url: destination.url)
        .ignoresSafeArea()
    }
    .task(id: copyFeedbackRevision) {
      guard copyFeedbackRevision > 0 else { return }
      try? await Task.sleep(for: .seconds(1.4))
      guard !Task.isCancelled else { return }
      withAnimation(.easeOut(duration: 0.16)) {
        copiedAll = false
      }
    }
  }

  @ViewBuilder
  private func sourceRow(_ source: AnswerSource, index: Int) -> some View {
    let trimmedSnippet = source.snippet?.trimmingCharacters(in: .whitespacesAndNewlines)
    let secondaryText: String? = {
      if let trimmedSnippet, !trimmedSnippet.isEmpty {
        return trimmedSnippet
      }
      if source.hasDistinctTitle {
        if let path = source.displayPath {
          return "\(source.host)\(path)"
        }
        return source.host
      }
      return source.displayPath
    }()

    Button {
      guard AnswerContentParser.isValidBrowsableURL(source.url) else { return }
      browserDestination = BrowserDestination(url: source.url)
    } label: {
      VStack(alignment: .leading, spacing: 6) {
        HStack(alignment: .center, spacing: 8) {
          SourceFaviconView(
            host: source.host,
            siteName: source.displaySiteName,
            size: 20
          )

          Text(source.displaySiteName)
            .font(.system(size: 14, weight: .medium))
            .foregroundStyle(theme.primaryForegroundColor.opacity(0.88))
            .lineLimit(1)

          Spacer(minLength: 8)

          if sources.count > 1 {
            Text("\(index + 1)")
              .font(.system(size: 11.5, weight: .medium, design: .rounded))
              .monospacedDigit()
              .foregroundStyle(theme.secondaryForegroundColor.opacity(0.6))
          }
        }

        Text(source.displayTitle)
          .font(.system(size: 16, weight: .medium))
          .foregroundStyle(theme.primaryForegroundColor)
          .lineSpacing(2)
          .lineLimit(3)
          .multilineTextAlignment(.leading)

        if let secondaryText, !secondaryText.isEmpty {
          Text(secondaryText)
            .font(.system(size: 13.5))
            .foregroundStyle(theme.secondaryForegroundColor)
            .lineSpacing(1.5)
            .lineLimit(trimmedSnippet?.isEmpty == false ? 2 : 1)
            .truncationMode(trimmedSnippet?.isEmpty == false ? .tail : .middle)
            .multilineTextAlignment(.leading)
            .padding(.top, 1)
        }
      }
      .padding(.horizontal, 20)
      .padding(.vertical, 15)
      .frame(maxWidth: .infinity, alignment: .leading)
      .contentShape(Rectangle())
    }
    .buttonStyle(.plain)
    .contextMenu {
      Button("Open", systemImage: "safari") {
        guard AnswerContentParser.isValidBrowsableURL(source.url) else { return }
        browserDestination = BrowserDestination(url: source.url)
      }
      Button("Copy Link", systemImage: "doc.on.doc") {
        UIPasteboard.general.string = source.url.absoluteString
        UIImpactFeedbackGenerator(style: .light).impactOccurred()
      }
      ShareLink(item: source.url) {
        Label("Share", systemImage: "square.and.arrow.up")
      }
    }
  }

  private func copyAllURLs() {
    let payload = sources.map(\.url.absoluteString).joined(separator: "\n")
    guard !payload.isEmpty else { return }
    UIPasteboard.general.string = payload
    UIImpactFeedbackGenerator(style: .light).impactOccurred()
    withAnimation(.easeOut(duration: 0.16)) {
      copiedAll = true
    }
    copyFeedbackRevision += 1
  }
}

struct InAppBrowserView: UIViewControllerRepresentable {
  let url: URL

  func makeUIViewController(context: Context) -> SFSafariViewController {
    let configuration = SFSafariViewController.Configuration()
    configuration.entersReaderIfAvailable = false
    configuration.barCollapsingEnabled = true
    return SFSafariViewController(url: url, configuration: configuration)
  }

  func updateUIViewController(_ controller: SFSafariViewController, context: Context) {}
}
