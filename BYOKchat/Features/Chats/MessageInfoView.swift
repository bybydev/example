import AppFoundation
import BYOKchatProviderCore
import SwiftUI

struct MessageInfoView: View {
  let message: ChatMessage
  let accountLabel: String?

  @Environment(\.dismiss) private var dismiss
  @Environment(AppModel.self) private var model
  @Environment(\.appFoundationTheme) private var theme

  @State private var messagePerformance: TelemetryPerformanceAggregate?
  @State private var omittedContextCount = 0
  @State private var showCatalogDetails = false

  private static let heroColumns = [
    GridItem(.flexible(), spacing: 10, alignment: .top),
    GridItem(.flexible(), spacing: 10, alignment: .top),
  ]

  private var billing: ChatBillingSnapshot { ChatBilling.snapshot(for: message) }

  private var hasModelMetadata: Bool {
    message.providerID != nil
      || !(accountLabel?.isEmpty ?? true)
      || message.modelID != nil
  }

  private var firstPricingSnapshot: ModelPricingSnapshot? {
    billing.requests.compactMap(\.pricing).first
  }

  private var hasPricingMetadata: Bool {
    firstPricingSnapshot != nil
      || billing.inputPricePerToken != nil
      || billing.outputPricePerToken != nil
  }

  private struct MessageTokenBuckets {
    let input: Int?
    let freshInput: Int?
    let cachedInput: Int
    let cacheWrite: Int
    let output: Int?
    let answerOutput: Int?
    let reasoning: Int

    init(usage: ProviderUsage?) {
      let rawInput = usage?.inputTokens.map { max(0, $0) }
      let rawOutput = usage?.outputTokens.map { max(0, $0) }
      let rawCached = max(0, usage?.cachedInputTokens ?? 0)
      let rawReasoning = max(0, usage?.reasoningTokens ?? 0)

      self.input = rawInput
      self.cachedInput = rawInput.map { min(rawCached, $0) } ?? rawCached
      self.freshInput = rawInput.map { max(0, $0 - min(rawCached, $0)) }
      self.cacheWrite = max(0, usage?.cacheWriteTokens ?? 0)
      self.output = rawOutput
      self.reasoning = rawReasoning
      self.answerOutput = rawOutput.map { max(0, $0 - rawReasoning) }
    }

    var total: Int? {
      guard let input, let output else { return nil }
      return input + output
    }

    var cacheHitRate: Double? {
      guard let input, input > 0, cachedInput > 0 else { return nil }
      return min(max(Double(cachedInput) / Double(input), 0), 1)
    }

    var hasAnyTokenCounts: Bool {
      input != nil || output != nil || cachedInput > 0 || cacheWrite > 0 || reasoning > 0
    }

    var barTotal: Int {
      (freshInput ?? 0) + cachedInput + (answerOutput ?? 0) + reasoning
    }
  }

  var body: some View {
    NavigationStack {
      ScrollView {
        VStack(alignment: .leading, spacing: 14) {
          headerSubtitle

          if message.role == .assistant {
            assistantHeroStrip
            usageCard
            if let performance = messagePerformance, performance.hasLatencyOrSpeedMetrics {
              performanceCard(performance)
            }
          }

          if hasModelMetadata {
            modelCard
          }

          requestCard

          if hasPricingMetadata {
            pricingCard
          }
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 12)
        .frame(maxWidth: .infinity, alignment: .topLeading)
      }
      .foregroundStyle(theme.primaryForegroundColor)
      .background(AppThemeBackground(theme: theme))
      .navigationTitle("Message Info")
      .navigationBarTitleDisplayMode(.inline)
      .toolbar {
        ToolbarItem(placement: .confirmationAction) {
          Button("Done") { dismiss() }
        }
      }
      .task(id: message.id) {
        await loadMessagePerformance()
      }
    }
  }

  // MARK: - Header Subtitle

  private var headerSubtitle: some View {
    HStack(spacing: 8) {
      Text(
        "\(message.role == .assistant ? "Generated" : "Sent") \(message.updatedAt.formatted(date: .abbreviated, time: .shortened))"
      )
      .font(.caption)
      .foregroundStyle(theme.secondaryForegroundColor)

      Spacer(minLength: 8)

      if let badge = statusBadge {
        Text(badge.label)
          .font(.caption2.weight(.semibold))
          .foregroundStyle(badge.tint)
          .padding(.horizontal, 8)
          .padding(.vertical, 3)
          .background(badge.tint.opacity(0.14), in: Capsule())
      }
    }
  }

  private var statusBadge: (label: String, tint: Color)? {
    switch message.status {
    case .failed: ("Failed", .red)
    case .cancelled: ("Stopped", .orange)
    case .interrupted: ("Interrupted", .orange)
    case .pending, .streaming, .complete: nil
    }
  }

  // MARK: - Assistant Hero Strip

  private var assistantHeroStrip: some View {
    let buckets = MessageTokenBuckets(usage: message.usage)

    let tokensValue: String = {
      if let total = buckets.total {
        return usageCompactTokens(total)
      }
      if let input = buckets.input {
        return usageCompactTokens(input)
      }
      if let output = buckets.output {
        return usageCompactTokens(output)
      }
      return "—"
    }()

    let tokensSubtitle: String = {
      var parts: [String] = []
      if let input = buckets.input {
        parts.append("\(usageCompactTokens(input)) in")
      }
      if let output = buckets.output {
        parts.append("\(usageCompactTokens(output)) out")
      }
      if let rate = buckets.cacheHitRate {
        parts.append("\(usagePercent(rate)) cached")
      }
      return parts.isEmpty ? "No usage reported" : parts.joined(separator: " · ")
    }()

    let costHeroValue: String = {
      guard let cost = billing.costUSD else { return "—" }
      let prefix = billing.isLowerBound ? "≥" : (billing.accuracy == .calculated ? "~" : "")
      return prefix + usageFormatUSD(cost)
    }()

    let costHeroSubtitle: String = {
      var parts: [String] = []
      if billing.modelRequestCount > 1 {
        parts.append(usageRequestCountLabel(billing.modelRequestCount))
      }
      if billing.costUSD == nil {
        parts.append("Unavailable")
      } else if !billing.isComplete {
        parts.append("Partial estimate")
      } else {
        switch billing.accuracy {
        case .providerReported: parts.append("Provider reported")
        case .calculated: parts.append("Estimated")
        case .unavailable: parts.append("Unavailable")
        }
      }
      return parts.joined(separator: " · ")
    }()

    return LazyVGrid(columns: Self.heroColumns, spacing: 10) {
      UsageAnalyticsHeroCard(
        title: billing.accuracy == .calculated ? "Est. Cost" : "Cost",
        value: costHeroValue,
        subtitle: costHeroSubtitle,
        symbol: "dollarsign.circle",
        tint: theme.accentColor
      )
      UsageAnalyticsHeroCard(
        title: "Tokens",
        value: tokensValue,
        subtitle: tokensSubtitle,
        symbol: "sum",
        tint: .teal
      )
    }
  }

  // MARK: - Usage Card

  private var usageCard: some View {
    let buckets = MessageTokenBuckets(usage: message.usage)
    let segments: [UsageAnalyticsBarSegment] = [
      .init(
        id: "fresh-input",
        label: buckets.cachedInput > 0 ? "Fresh Input" : "Input",
        value: Double(buckets.freshInput ?? 0),
        color: theme.accentColor
      ),
      .init(
        id: "cached-input",
        label: "Cached Input",
        value: Double(buckets.cachedInput),
        color: .green
      ),
      .init(
        id: "output",
        label: buckets.reasoning > 0 ? "Answer Output" : "Output",
        value: Double(buckets.answerOutput ?? 0),
        color: .teal
      ),
      .init(
        id: "reasoning",
        label: "Reasoning",
        value: Double(buckets.reasoning),
        color: .indigo
      ),
    ]

    return UsageAnalyticsCardContainer {
      HStack(spacing: 8) {
        Label("Usage", systemImage: "square.stack.3d.up")
          .font(.subheadline.weight(.semibold))
          .foregroundStyle(theme.primaryForegroundColor)
          .accessibilityAddTraits(.isHeader)

        Spacer(minLength: 8)

        if let cacheHitRate = buckets.cacheHitRate {
          Text("\(usagePercent(cacheHitRate)) cache hit")
            .font(.caption2.weight(.semibold).monospacedDigit())
            .foregroundStyle(.green)
            .padding(.horizontal, 8)
            .padding(.vertical, 3)
            .background(Color.green.opacity(0.14), in: Capsule())
        }
      }

      if buckets.barTotal > 0 {
        UsageAnalyticsProportionalBar(segments: segments, height: 8)
      }

      VStack(alignment: .leading, spacing: 8) {
        if buckets.hasAnyTokenCounts {
          if let fresh = buckets.freshInput {
            tokenDotRow(
              label: buckets.cachedInput > 0 ? "Fresh input" : "Input",
              value: usageTokenCount(fresh),
              color: theme.accentColor
            )
          }
          if buckets.cachedInput > 0 {
            tokenDotRow(
              label: "Cached input",
              value: usageCachedTokensWithRate(
                cached: buckets.cachedInput,
                input: buckets.input ?? 0,
                compact: false
              ),
              color: .green
            )
          }
          if buckets.cacheWrite > 0 {
            UsageAnalyticsLabeledRow("Cache write", value: usageTokenCount(buckets.cacheWrite))
          }
          if let answer = buckets.answerOutput {
            tokenDotRow(
              label: buckets.reasoning > 0 ? "Answer output" : "Output",
              value: usageTokenCount(answer),
              color: .teal
            )
          }
          if buckets.reasoning > 0 {
            tokenDotRow(
              label: "Reasoning",
              value: usageTokenCount(buckets.reasoning),
              color: .indigo
            )
          }
          if let total = buckets.total {
            Divider()
              .overlay(theme.borderColor.opacity(0.6))
            UsageAnalyticsLabeledRow("Total tokens", value: usageTokenCount(total))
          }
        }

        UsageAnalyticsLabeledRow(costLabel, value: costValue)

        Text(costFootnote)
          .font(.caption2)
          .foregroundStyle(theme.secondaryForegroundColor.opacity(0.85))
          .fixedSize(horizontal: false, vertical: true)
          .padding(.top, 2)
      }
    }
  }

  private func tokenDotRow(label: String, value: String, color: Color) -> some View {
    HStack(alignment: .firstTextBaseline, spacing: 8) {
      Circle()
        .fill(color)
        .frame(width: 7, height: 7)
      Text(label)
        .font(.subheadline)
        .foregroundStyle(theme.secondaryForegroundColor)
      Spacer(minLength: 12)
      Text(value)
        .font(.subheadline.monospacedDigit())
        .foregroundStyle(theme.primaryForegroundColor)
        .multilineTextAlignment(.trailing)
    }
  }

  // MARK: - Performance Card

  private func performanceCard(_ performance: TelemetryPerformanceAggregate) -> some View {
    let isMultiRequest = performance.providerRequestCount > 1

    return UsageAnalyticsSectionCard(title: "Performance", symbol: "waveform.path.ecg") {
      VStack(alignment: .leading, spacing: 10) {
        ViewThatFits(in: .horizontal) {
          HStack(alignment: .top, spacing: 8) {
            performanceTiles(performance, isMultiRequest: isMultiRequest)
          }

          LazyVGrid(
            columns: [
              GridItem(.flexible(), spacing: 8, alignment: .top),
              GridItem(.flexible(), spacing: 8, alignment: .top),
            ],
            spacing: 8
          ) {
            performanceTiles(performance, isMultiRequest: isMultiRequest)
          }
        }

        if isMultiRequest, let totalDuration = performance.totalDurationMilliseconds {
          UsageAnalyticsLabeledRow("Total duration", value: usageDuration(totalDuration))
        }
      }
    }
  }

  @ViewBuilder
  private func performanceTiles(
    _ performance: TelemetryPerformanceAggregate,
    isMultiRequest: Bool
  ) -> some View {
    if let ttft = performance.medianTTFTMilliseconds {
      metricTile(
        title: isMultiRequest ? "Median TTFT" : "TTFT",
        value: usageDuration(ttft)
      )
    }
    if let duration = performance.medianDurationMilliseconds {
      metricTile(
        title: isMultiRequest ? "Median Req." : "Duration",
        value: usageDuration(duration)
      )
    }
    if let speed = performance.medianOutputTokensPerSecond {
      metricTile(
        title: isMultiRequest ? "Median Speed" : "Speed",
        value: usageRate(speed)
      )
    }
  }

  private func metricTile(title: String, value: String) -> some View {
    VStack(alignment: .leading, spacing: 3) {
      Text(title)
        .font(.caption2.weight(.medium))
        .foregroundStyle(theme.secondaryForegroundColor)
        .lineLimit(1)
      Text(value)
        .font(.system(size: 14, weight: .semibold, design: .rounded).monospacedDigit())
        .foregroundStyle(theme.primaryForegroundColor)
        .lineLimit(1)
        .minimumScaleFactor(0.75)
    }
    .padding(.horizontal, 9)
    .padding(.vertical, 8)
    .frame(maxWidth: .infinity, alignment: .leading)
    .background(
      theme.backgroundColor.opacity(0.65),
      in: RoundedRectangle(cornerRadius: 9, style: .continuous)
    )
    .overlay {
      RoundedRectangle(cornerRadius: 9, style: .continuous)
        .strokeBorder(theme.borderColor.opacity(0.75), lineWidth: 0.5)
    }
  }

  // MARK: - Model Card

  private var modelCard: some View {
    UsageAnalyticsSectionCard(title: "Model", symbol: "cpu") {
      VStack(alignment: .leading, spacing: 8) {
        if let providerID = message.providerID {
          UsageAnalyticsLabeledRow("Provider", value: usageDisplayName(providerID.rawValue))
        }
        if let accountLabel, !accountLabel.isEmpty {
          UsageAnalyticsLabeledRow("Account", value: accountLabel)
        }
        if let modelID = message.modelID {
          HStack(alignment: .firstTextBaseline, spacing: 12) {
            Text("Model")
              .foregroundStyle(theme.secondaryForegroundColor)
            Spacer(minLength: 12)
            Text(modelID.rawValue)
              .foregroundStyle(theme.primaryForegroundColor)
              .multilineTextAlignment(.trailing)
              .lineLimit(2)
              .textSelection(.enabled)
          }
          .font(.subheadline)
        }
      }
    }
  }

  // MARK: - Request Card

  private var requestCard: some View {
    UsageAnalyticsSectionCard(title: "Request", symbol: "doc.text.magnifyingglass") {
      VStack(alignment: .leading, spacing: 8) {
        if let badge = statusBadge {
          HStack(alignment: .firstTextBaseline, spacing: 12) {
            Text("Status")
              .foregroundStyle(theme.secondaryForegroundColor)
            Spacer(minLength: 12)
            Text(badge.label)
              .fontWeight(.medium)
              .foregroundStyle(badge.tint)
          }
          .font(.subheadline)
        }
        if message.status == .failed, let errorCode = message.errorCode, !errorCode.isEmpty {
          UsageAnalyticsLabeledRow("Error code", value: usageErrorTitle(errorCode))
        }
        if billing.modelRequestCount > 0 {
          UsageAnalyticsLabeledRow("Model requests", value: String(billing.modelRequestCount))
        }
        if billing.toolCallCount > 0 {
          UsageAnalyticsLabeledRow("Tool calls", value: String(billing.toolCallCount))
        }
        if billing.webSearchCount > 0 {
          UsageAnalyticsLabeledRow("Web searches", value: String(billing.webSearchCount))
        }
        if omittedContextCount > 0 {
          HStack(alignment: .firstTextBaseline, spacing: 12) {
            Text("Context trimmed")
              .foregroundStyle(theme.secondaryForegroundColor)
            Spacer(minLength: 12)
            Label(
              "\(omittedContextCount.formatted()) earlier \(omittedContextCount == 1 ? "message" : "messages")",
              systemImage: "scissors"
            )
            .font(.subheadline.monospacedDigit())
            .foregroundStyle(.orange)
            .multilineTextAlignment(.trailing)
          }
          .font(.subheadline)
        }
        if let finishReason = message.finishReason, !finishReason.isEmpty {
          UsageAnalyticsLabeledRow("Finish reason", value: usageFinishReasonTitle(finishReason))
        }
        HStack(alignment: .firstTextBaseline, spacing: 12) {
          Text(message.role == .assistant ? "Generated" : "Sent")
            .foregroundStyle(theme.secondaryForegroundColor)
          Spacer(minLength: 12)
          Text(message.updatedAt, format: .dateTime.year().month().day().hour().minute().second())
            .foregroundStyle(theme.primaryForegroundColor)
            .monospacedDigit()
            .multilineTextAlignment(.trailing)
        }
        .font(.subheadline)
      }
    }
  }

  // MARK: - Pricing Snapshot Card

  private var pricingCard: some View {
    let isMultiRequest = billing.modelRequestCount > 1

    return UsageAnalyticsSectionCard(title: "Pricing Snapshot", symbol: "tag") {
      VStack(alignment: .leading, spacing: 8) {
        if let price = billing.inputPricePerToken {
          UsageAnalyticsLabeledRow(
            isMultiRequest ? "First request input / 1M" : "Input / 1M",
            value: usagePricePerMillion(price)
          )
        }
        if let price = billing.outputPricePerToken {
          UsageAnalyticsLabeledRow(
            isMultiRequest ? "First request output / 1M" : "Output / 1M",
            value: usagePricePerMillion(price)
          )
        }

        if let snapshot = firstPricingSnapshot {
          if let sourceURL = snapshot.sourceURL,
            let url = URL(string: sourceURL),
            url.scheme == "https"
          {
            Divider()
              .overlay(theme.borderColor.opacity(0.6))
            Link(destination: url) {
              HStack(spacing: 6) {
                Text("Official pricing")
                  .font(.subheadline.weight(.medium))
                Spacer(minLength: 8)
                Image(systemName: "arrow.up.right")
                  .font(.caption.weight(.semibold))
              }
              .foregroundStyle(theme.accentColor)
              .contentShape(Rectangle())
            }
          }

          Divider()
            .overlay(theme.borderColor.opacity(0.6))

          DisclosureGroup("Catalog details", isExpanded: $showCatalogDetails) {
            VStack(alignment: .leading, spacing: 8) {
              UsageAnalyticsLabeledRow(
                "Source",
                value: snapshot.source == "remoteCatalog"
                  ? "Remote catalog"
                  : snapshot.source == "bundledCatalog"
                    ? "Bundled catalog"
                    : "Model API"
              )
              if let version = snapshot.version {
                UsageAnalyticsLabeledRow("Version", value: version)
              }
              if let verified = snapshot.verifiedAt {
                UsageAnalyticsLabeledRow("Verified", value: verified)
              }
            }
            .padding(.top, 8)
          }
          .font(.subheadline)
          .tint(theme.secondaryForegroundColor)
        }

        Text(
          isMultiRequest
            ? "Prices and billing rules are stored per request. The rates shown are for the first request; tool rounds may differ. Later price changes do not rewrite saved spend."
            : "Prices and billing rules are stored per request. Later price changes do not rewrite saved spend."
        )
        .font(.caption2)
        .foregroundStyle(theme.secondaryForegroundColor.opacity(0.85))
        .fixedSize(horizontal: false, vertical: true)
        .padding(.top, 2)
      }
    }
  }

  // MARK: - Data Loading & Billing Copy

  private func loadMessagePerformance() async {
    guard message.role == .assistant else {
      messagePerformance = nil
      omittedContextCount = 0
      return
    }
    let events = await model.telemetryRecorder.loadMessageAnalytics(messageID: message.id)
    let performance = UsageAnalytics.messagePerformance(
      messageID: message.id,
      telemetryEvents: events,
      range: .all
    )
    messagePerformance = performance.hasLatencyOrSpeedMetrics ? performance : nil
    omittedContextCount = UsageAnalytics.messageOmittedContextCount(
      messageID: message.id,
      telemetryEvents: events
    )
  }

  private var costLabel: String {
    switch billing.accuracy {
    case .providerReported: "Cost"
    case .calculated: "Estimated cost"
    case .unavailable: "Cost"
    }
  }

  private var costValue: String {
    guard let cost = billing.costUSD else { return "Unavailable" }
    let prefix = billing.isLowerBound ? "≥" : (billing.accuracy == .calculated ? "~" : "")
    let suffix: String = {
      guard !billing.isComplete, billing.accuracy == .calculated, billing.webSearchCount > 0 else {
        return billing.isComplete ? "" : " (partial)"
      }
      return " + \(UsageAnalyticsFormatting.webSearchCountLabel(billing.webSearchCount))"
    }()
    return prefix + usageFormatUSD(cost) + suffix
  }

  private var costFootnote: String {
    if billing.requests.contains(where: { $0.missingDimensions.contains("provider billing scope") }) {
      return "Includes the reported OpenRouter account charge. Upstream provider cost is excluded, so total inference spend is incomplete."
    }
    if !billing.isComplete {
      let missing = Set(billing.requests.flatMap(\.missingDimensions))
      var reasons: [String] = []
      if missing.contains("supported model pricing") {
        reasons.append("No supported price was available for the saved model and connection. Official catalog rates cover only listed model IDs and supported direct-provider endpoints.")
      }
      if missing.contains("matching model and account configuration") {
        reasons.append("The returned model differed from the requested model, or the connection changed during the request.")
      }
      if missing.contains("request usage") {
        reasons.append("The provider did not supply request usage.")
      }
      if missing.contains("supported billing context") {
        reasons.append("The provider used a billing mode that the saved pricing rule does not support.")
      }
      if missing.contains("additional provider charges"), billing.webSearchCount > 0 {
        reasons.append("Separate provider web search fees are billed on top of the estimated token cost.")
      }
      if !reasons.isEmpty {
        return reasons.joined(separator: " ") + " Saved costs are estimates and may differ from provider charges."
      }
      return "Cost is incomplete or unavailable because some requests lack usage, pricing, or supported billing details. A partial estimate is not a guaranteed minimum."
    }
    switch billing.accuracy {
    case .providerReported:
      return "Cost was reported by the provider for the saved requests."
    case .calculated:
      return "Estimated from usage and the prices and billing rules saved for each request."
    case .unavailable:
      return "Cost is unavailable for the saved requests."
    }
  }
}
