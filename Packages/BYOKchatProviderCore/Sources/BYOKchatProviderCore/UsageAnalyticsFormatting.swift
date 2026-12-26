import Foundation

public struct UsageAnalyticsTokenMix: Sendable, Equatable {
  public let freshInputTokens: Int
  public let cachedInputTokens: Int
  public let answerOutputTokens: Int
  public let reasoningTokens: Int
  public let cacheWriteTokens: Int

  /// Splits `ChatUsageAggregate` into non-overlapping token buckets for Token Mix
  /// visualizations. Every adapter reports `cachedInputTokens` as a subset of
  /// `inputTokens` and `reasoningTokens` as a subset of `outputTokens`, so we
  /// subtract both subsets to avoid double-counting.
  public init(aggregate: ChatUsageAggregate) {
    let totalInput = max(0, aggregate.inputTokens)
    let totalOutput = max(0, aggregate.outputTokens)
    let cached = min(max(0, aggregate.cachedInputTokens), totalInput)
    let fresh = max(0, totalInput - cached)
    let reasoning = max(0, aggregate.reasoningTokens)
    let answer = max(0, totalOutput - reasoning)

    self.freshInputTokens = fresh
    self.cachedInputTokens = cached
    self.answerOutputTokens = answer
    self.reasoningTokens = reasoning
    self.cacheWriteTokens = max(0, aggregate.cacheWriteTokens)
  }

  public var totalTokens: Int {
    freshInputTokens + cachedInputTokens + answerOutputTokens + reasoningTokens
  }

  public var isEmpty: Bool {
    totalTokens == 0
  }

  public var outputRowLabel: String {
    reasoningTokens > 0 ? "Answer Output" : "Output"
  }

  public var cacheHitRate: Double? {
    let totalInput = freshInputTokens + cachedInputTokens
    guard totalInput > 0, cachedInputTokens > 0 else { return nil }
    return min(max(Double(cachedInputTokens) / Double(totalInput), 0), 1)
  }

  public func share(for count: Int) -> Double {
    guard totalTokens > 0, count > 0 else { return 0 }
    return Double(count) / Double(totalTokens)
  }
}

public enum UsageAnalyticsFormatting {
  public static func buildModelDisplayNameIndex(
    modelsByAccount: [ProviderAccountID: [AccountModelRecord]]
  ) -> [String: String] {
    var index: [String: String] = [:]
    for kind in ProviderKind.catalog {
      for seed in kind.seedModels {
        let label = seed.displayName.trimmingCharacters(in: .whitespacesAndNewlines)
        if !label.isEmpty, index[seed.id.rawValue] == nil {
          index[seed.id.rawValue] = label
        }
      }
    }

    let sortedAccountIDs = modelsByAccount.keys.sorted { $0.rawValue < $1.rawValue }
    var manualFallbacks: [String: String] = [:]
    var discoveredNames: [String: String] = [:]
    for accountID in sortedAccountIDs {
      guard let records = modelsByAccount[accountID] else { continue }
      for record in records {
        let label = record.model.displayName.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !label.isEmpty else { continue }
        let rawID = record.model.id.rawValue
        if !record.isManual {
          if discoveredNames[rawID] == nil {
            discoveredNames[rawID] = label
          }
        } else if manualFallbacks[rawID] == nil {
          manualFallbacks[rawID] = label
        }
      }
    }
    for (id, label) in manualFallbacks {
      index[id] = label
    }
    for (id, label) in discoveredNames {
      index[id] = label
    }
    return index
  }

  public static func providerDisplayName(
    _ raw: String,
    accounts: [ProviderAccount] = [],
    fallbackLabel: String? = nil
  ) -> String {
    let trimmedRaw = raw.trimmingCharacters(in: .whitespacesAndNewlines)
    if StarterPreviewTarget.isStarterProvider(ProviderID(rawValue: trimmedRaw.lowercased())) {
      return StarterPreviewTarget.providerDisplayName
    }
    let kind = ProviderKind(providerID: ProviderID(rawValue: trimmedRaw.lowercased()))
    if !kind.displayName.isEmpty {
      return kind.displayName
    }
    if let matched = accounts.first(where: {
      $0.providerID.rawValue.caseInsensitiveCompare(trimmedRaw) == .orderedSame
        || $0.id.rawValue.caseInsensitiveCompare(trimmedRaw) == .orderedSame
    }) {
      let trimmed = matched.label.trimmingCharacters(in: .whitespacesAndNewlines)
      if !trimmed.isEmpty { return trimmed }
    }
    if let fallbackLabel {
      let trimmed = fallbackLabel.trimmingCharacters(in: .whitespacesAndNewlines)
      if !trimmed.isEmpty { return trimmed }
    }
    if UUID(uuidString: trimmedRaw) != nil {
      return "Custom Provider"
    }
    return raw
  }

  public static func modelDisplayName(
    _ rawModelID: String,
    modelsByAccount: [ProviderAccountID: [AccountModelRecord]] = [:]
  ) -> String {
    let trimmedID = rawModelID.trimmingCharacters(in: .whitespacesAndNewlines)
    guard !trimmedID.isEmpty else { return rawModelID }
    if trimmedID == StarterPreviewTarget.modelID.rawValue {
      return StarterPreviewTarget.modelDisplayName
    }

    let sortedAccountIDs = modelsByAccount.keys.sorted { $0.rawValue < $1.rawValue }
    var manualFallback: String?
    for accountID in sortedAccountIDs {
      guard let records = modelsByAccount[accountID] else { continue }
      if let match = records.first(where: { $0.model.id.rawValue == trimmedID }) {
        let label = match.model.displayName.trimmingCharacters(in: .whitespacesAndNewlines)
        if !label.isEmpty {
          if !match.isManual {
            return label
          }
          if manualFallback == nil {
            manualFallback = label
          }
        }
      }
    }
    if let manualFallback {
      return manualFallback
    }
    for kind in ProviderKind.catalog {
      if let seed = kind.seedModels.first(where: { $0.id.rawValue == trimmedID }) {
        let label = seed.displayName.trimmingCharacters(in: .whitespacesAndNewlines)
        if !label.isEmpty { return label }
      }
    }
    return rawModelID
  }

  public static func requestCountLabel(_ count: Int) -> String {
    count == 1 ? "1 request" : "\(count.formatted()) requests"
  }

  public static func webSearchCountLabel(_ count: Int) -> String {
    count == 1 ? "1 web search" : "\(count.formatted()) web searches"
  }

  public static func tokenCount(_ value: Int) -> String {
    value.formatted(.number.grouping(.automatic))
  }

  public static func compactTokens(_ value: Int) -> String {
    let number = Double(value)
    if value >= 999_950 {
      return String(format: "%.2fM", number / 1_000_000)
    }
    if value >= 1_000 {
      return String(format: "%.1fK", number / 1_000)
    }
    return value.formatted()
  }

  public static func cachedTokensWithRate(
    cached: Int,
    input: Int,
    compact: Bool = true
  ) -> String {
    let formatted = compact ? compactTokens(cached) : tokenCount(cached)
    guard input > 0, cached > 0 else { return formatted }
    let rate = min(max(Double(cached) / Double(input), 0), 1)
    return "\(formatted) (\(percent(rate)))"
  }

  public static func finishReasonTitle(_ raw: String) -> String {
    let normalized = raw.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
    switch normalized {
    case "stop", "end_turn", "completed", "complete":
      return "Completed"
    case "length", "max_tokens", "max_output_tokens", "model_length":
      return "Max tokens reached"
    case "tool_calls", "tool_use", "function_call":
      return "Tool calls"
    case "content_filter", "safety", "recitation", "refusal":
      return "Filtered by safety"
    case "pause_turn":
      return "Paused"
    case "stop_sequence":
      return "Stop sequence"
    case "cancelled", "canceled":
      return "Stopped"
    default:
      return errorTitle(normalized)
    }
  }

  public static func pricePerMillion(_ perToken: Decimal) -> String {
    formatUSD(perToken * Decimal(1_000_000))
  }

  public static func aggregateCostText(_ aggregate: ChatUsageAggregate) -> String {
    guard aggregate.assistantMessageCount > 0 else { return "No requests" }
    guard aggregate.hasKnownCost else { return "Unavailable" }
    let prefix = aggregate.isLowerBound ? "≥" : (aggregate.hasEstimatedCost ? "~" : "")
    return prefix + formatUSD(aggregate.costUSD) + (aggregate.hasPartialCost ? " (partial)" : "")
  }

  public static func formatUSD(_ cost: Decimal) -> String {
    let value = NSDecimalNumber(decimal: cost).doubleValue
    let magnitude = abs(value)
    if magnitude == 0 {
      return "$0.00"
    }
    if magnitude < 0.0009995 {
      return String(format: "$%.6f", value)
    }
    if magnitude < 0.99995 {
      return String(format: "$%.4f", value)
    }
    return String(format: "$%.2f", value)
  }

  public static func historyFootnote(_ aggregate: ChatUsageAggregate) -> String {
    let cost = aggregate.hasPartialCost
      ? "Costs are incomplete: some requests lack usage, pricing, or supported billing details. Estimates may differ from provider charges. "
      : "Calculated costs are estimates; provider-reported costs use the reported billing scope. "
    let scope = aggregate.scopedProviderCostMessageCount > 0
      ? "OpenRouter BYOK subtotals include its account charge; upstream provider spend is excluded. "
      : ""
    return cost + scope + "Totals come from saved chat history. Regenerating, editing, or deleting messages can reduce them. API-key usage in other apps is excluded."
  }

  public static func duration(_ milliseconds: Double?) -> String {
    guard let milliseconds, milliseconds.isFinite, milliseconds >= 0 else { return "—" }
    if milliseconds < 999.5 {
      return "\(Int(milliseconds.rounded())) ms"
    }
    if milliseconds < 9_995 {
      return String(format: "%.2f s", milliseconds / 1_000)
    }
    return String(format: "%.1f s", milliseconds / 1_000)
  }

  public static func rate(_ value: Double?) -> String {
    guard let value, value.isFinite, value >= 0 else { return "—" }
    return String(format: "%.1f tok/s", value)
  }

  public static func percent(_ value: Double?) -> String {
    guard let value, value.isFinite else { return "—" }
    return value.formatted(.percent.precision(.fractionLength(0...1)))
  }

  public static func categoryTitle(_ category: TelemetryCategory) -> String {
    switch category {
    case .mcp: "MCP"
    default: category.rawValue.capitalized
    }
  }

  public static func errorTitle(_ raw: String) -> String {
    let acronyms: [String: String] = [
      "http": "HTTP",
      "https": "HTTPS",
      "mcp": "MCP",
      "url": "URL",
      "uri": "URI",
      "api": "API",
      "id": "ID",
      "ids": "IDs",
      "json": "JSON",
      "sse": "SSE",
      "tls": "TLS",
      "ssl": "SSL",
      "eof": "EOF",
      "dns": "DNS",
      "tcp": "TCP",
      "udp": "UDP",
      "ip": "IP",
      "utf8": "UTF-8",
      "oauth": "OAuth",
      "byok": "BYOK",
    ]
    return raw
      .replacingOccurrences(of: "_", with: " ")
      .replacingOccurrences(of: "-", with: " ")
      .split(whereSeparator: \.isWhitespace)
      .map { part in
        let lower = part.lowercased()
        return acronyms[lower] ?? part.capitalized
      }
      .joined(separator: " ")
  }

  public static func resolveModelContextWindow(
    conversation: ChatConversation,
    accounts: [ProviderAccount],
    modelsByAccount: [ProviderAccountID: [AccountModelRecord]]
  ) -> Int? {
    let account = accounts.first { $0.id == conversation.accountID }
    let modelRecord = modelsByAccount[conversation.accountID]?
      .first { $0.model.id == conversation.modelID }
    let kind = account?.kind ?? ProviderKind(providerID: conversation.providerID)
    let resolved = ModelCapabilityResolver.resolve(
      kind: kind,
      modelID: conversation.modelID,
      model: modelRecord?.model
    )
    if let window = resolved.contextWindow, window > 0 {
      return window
    }
    if let rawWindow = modelRecord?.model.contextWindow, rawWindow > 0 {
      return rawWindow
    }
    return nil
  }

  public static func conversationContextUsage(
    conversation: ChatConversation,
    telemetryEvents: [TelemetryEvent],
    accounts: [ProviderAccount],
    modelsByAccount: [ProviderAccountID: [AccountModelRecord]]
  ) -> ConversationContextUsage? {
    let modelWindow = resolveModelContextWindow(
      conversation: conversation,
      accounts: accounts,
      modelsByAccount: modelsByAccount
    )
    guard let usage = UsageAnalytics.latestContextUsage(
      conversation: conversation,
      telemetryEvents: telemetryEvents,
      modelContextWindow: modelWindow
    ) else {
      return nil
    }
    let omitted = max(usage.omittedMessageCount, max(0, conversation.lastContextOmittedMessageCount))
    guard omitted != usage.omittedMessageCount else { return usage }
    return ConversationContextUsage(
      usedInputTokens: usage.usedInputTokens,
      contextWindow: usage.contextWindow,
      omittedMessageCount: omitted,
      isEstimated: usage.isEstimated
    )
  }
}
