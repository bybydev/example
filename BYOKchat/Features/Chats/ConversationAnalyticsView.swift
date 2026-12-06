import AppFoundation
import BYOKchatProviderCore
import Foundation
import SwiftUI

struct ConversationAnalyticsView: View {
  let conversation: ChatConversation
  var isModal: Bool = true

  @Environment(\.dismiss) private var dismiss
  @Environment(AppModel.self) private var model
  @Environment(\.appFoundationTheme) private var theme

  @State private var analytics: UsageAnalyticsModel?
  @State private var showAllErrors = false
  @State private var didTrackOpening = false

  private struct ConversationLoadKey: Equatable {
    let conversationID: ConversationID
    let messageCount: Int
    let updatedAt: Date
  }

  private static let heroColumns = [
    GridItem(.flexible(), spacing: 10, alignment: .top),
    GridItem(.flexible(), spacing: 10, alignment: .top),
  ]

  private var navigationTitleText: String {
    let trimmed = conversation.title.trimmingCharacters(in: .whitespacesAndNewlines)
    return trimmed.isEmpty ? "Chat Analytics" : trimmed
  }

  private var subtitleText: String {
    "All-time chat analytics · updated \(conversation.updatedAt.formatted(date: .abbreviated, time: .shortened))"
  }

  private var loadKey: ConversationLoadKey {
    ConversationLoadKey(
      conversationID: conversation.id,
      messageCount: conversation.messages.count,
      updatedAt: conversation.updatedAt
    )
  }

  private var isCurrentConversationLoaded: Bool {
    guard let analytics else { return false }
    return analytics.hasLoadedConversation && analytics.loadedConversationID == conversation.id
  }

  var body: some View {
    Group {
      if isModal {
        NavigationStack {
          content
        }
      } else {
        content
      }
    }
  }

  private var content: some View {
    ScrollView {
      VStack(alignment: .leading, spacing: 14) {
        Text(subtitleText)
          .font(.caption)
          .foregroundStyle(theme.secondaryForegroundColor)

        if isCurrentConversationLoaded, let analytics {
          loadedContent(analytics)
        } else {
          UsageAnalyticsConversationSkeleton()
        }
      }
      .padding(.horizontal, 16)
      .padding(.vertical, 12)
      .frame(maxWidth: .infinity, alignment: .topLeading)
    }
    .refreshable {
      await loadConversation(retry: false)
    }
    .foregroundStyle(theme.primaryForegroundColor)
    .background(AppThemeBackground(theme: theme))
    .navigationTitle(navigationTitleText)
    .navigationBarTitleDisplayMode(.inline)
    .toolbar {
      if isModal {
        ToolbarItem(placement: .confirmationAction) {
          Button("Done") { dismiss() }
        }
      }
    }
    .task(id: loadKey) {
      if !didTrackOpening {
        didTrackOpening = true
        BYOKAppAnalytics.track(.featureOpened, dimension: .analytics)
      }
      await loadConversation(retry: false)
    }
  }

  @ViewBuilder
  private func loadedContent(_ analytics: UsageAnalyticsModel) -> some View {
    let snapshot = analytics.conversationSnapshot
    let contextUsage = analytics.conversationContextUsage

    conversationHeroStrip(messageCount: conversation.messages.count, snapshot: snapshot)

    if let contextUsage {
      contextWindowCard(contextUsage)
    }

    UsageAnalyticsTokenMixCard(aggregate: snapshot.aggregate)

    if analytics.conversationTelemetryUnavailable {
      UsageAnalyticsUnavailableCard(isDisabled: analytics.isLoadingConversation) {
        Task { await loadConversation(retry: true) }
      }
    } else if !hasTelemetryActivity(snapshot.performance) && snapshot.failureBreakdown.isEmpty {
      noTelemetryCard(hasSavedReplies: snapshot.aggregate.assistantMessageCount > 0)
    } else {
      UsageAnalyticsPerformanceCard(
        performance: snapshot.performance,
        failures: snapshot.failureBreakdown,
        includeToolAndMCP: true,
        singleRequestAware: true,
        showAllErrors: $showAllErrors
      )
    }

    if !snapshot.modelBreakdown.isEmpty {
      breakdownCard(
        title: "Models",
        symbol: "cpu",
        rows: snapshot.modelBreakdown,
        displayName: { analytics.conversationModelDisplayName(for: $0) }
      )
    }

    if !snapshot.providerBreakdown.isEmpty {
      breakdownCard(
        title: "Providers",
        symbol: "server.rack",
        rows: snapshot.providerBreakdown,
        displayName: { analytics.conversationProviderDisplayName(for: $0) }
      )
    }

    Label(usageHistoryFootnote(snapshot.aggregate), systemImage: "info.circle")
      .font(.caption)
      .foregroundStyle(theme.secondaryForegroundColor)
      .fixedSize(horizontal: false, vertical: true)
      .padding(.horizontal, 2)
      .padding(.bottom, 8)
  }

  private func conversationHeroStrip(
    messageCount: Int,
    snapshot: ConversationUsageAnalyticsSnapshot
  ) -> some View {
    let aggregate = snapshot.aggregate
    let performance = snapshot.performance
    let replyCount = aggregate.assistantMessageCount

    return LazyVGrid(columns: Self.heroColumns, spacing: 10) {
      UsageAnalyticsHeroCard(
        title: "Spend",
        value: usageAggregateCostText(aggregate),
        subtitle: usageRequestCountLabel(aggregate.modelRequestCount),
        symbol: "dollarsign.circle",
        tint: theme.accentColor
      )
      UsageAnalyticsHeroCard(
        title: "Tokens",
        value: usageCompactTokens(aggregate.totalTokens),
        subtitle: "\(usageCompactTokens(aggregate.inputTokens)) in · \(usageCompactTokens(aggregate.outputTokens)) out",
        symbol: "sum",
        tint: .teal
      )
      UsageAnalyticsHeroCard(
        title: "Messages",
        value: messageCount.formatted(),
        subtitle: "\(replyCount.formatted()) \(replyCount == 1 ? "reply" : "replies")",
        symbol: "text.bubble",
        tint: .indigo
      )
      UsageAnalyticsHeroCard(
        title: "Speed",
        value: usageRate(performance.medianOutputTokensPerSecond),
        subtitle: performance.medianTTFTMilliseconds.map { "\(usageDuration($0)) TTFT" } ?? "No recent telemetry",
        symbol: "gauge.with.dots.needle.67percent",
        tint: .green
      )
    }
  }

  private func contextWindowCard(_ contextUsage: ConversationContextUsage) -> some View {
    UsageAnalyticsSectionCard(title: "Context Window", symbol: "gauge.with.dots.needle.33percent") {
      VStack(alignment: .leading, spacing: 9) {
        if let window = contextUsage.contextWindow, let fill = contextUsage.fillFraction {
          UsageAnalyticsLabeledRow(
            "Latest Turn",
            value: "\(usageCompactTokens(contextUsage.usedInputTokens)) / \(usageCompactTokens(window)) (\(usagePercent(fill)))"
          )
          ProgressView(value: fill)
            .tint(fill >= 0.95 ? .red : fill >= 0.8 ? .orange : theme.accentColor)
        } else {
          UsageAnalyticsLabeledRow(
            "Latest Turn Input",
            value: usageCompactTokens(contextUsage.usedInputTokens)
          )
        }

        if contextUsage.omittedMessageCount > 0 {
          Label(
            "\(contextUsage.omittedMessageCount.formatted()) earlier \(contextUsage.omittedMessageCount == 1 ? "message" : "messages") omitted to fit context",
            systemImage: "scissors"
          )
          .font(.caption)
          .foregroundStyle(.orange)
        }

        Text(
          contextUsage.isEstimated
            ? "Estimated from the latest built request context."
            : "Based on the latest request's input tokens."
        )
        .font(.caption2)
        .foregroundStyle(theme.secondaryForegroundColor.opacity(0.85))
      }
    }
  }

  private func noTelemetryCard(hasSavedReplies: Bool) -> some View {
    UsageAnalyticsSectionCard(
      title: hasSavedReplies ? "No Recent Performance Data" : "No Performance Data Yet",
      symbol: "waveform.path.ecg"
    ) {
      Text(
        hasSavedReplies
          ? "Local performance telemetry is retained for up to 30 days. Saved usage and spend above remain available."
          : "Send a message in this chat to start collecting local performance metrics."
      )
      .font(.footnote)
      .foregroundStyle(theme.secondaryForegroundColor)
    }
  }

  private func breakdownCard(
    title: String,
    symbol: String,
    rows: [UsageAnalyticsBreakdown],
    displayName: @escaping (String) -> String
  ) -> some View {
    let useCostBasis = rows.contains { $0.aggregate.hasKnownCost && $0.aggregate.costUSD > 0 }
    let metricValue: (UsageAnalyticsBreakdown) -> Double = { row in
      if useCostBasis {
        return row.aggregate.hasKnownCost
          ? max(0, NSDecimalNumber(decimal: row.aggregate.costUSD).doubleValue)
          : 0
      }
      if row.aggregate.totalTokens > 0 {
        return Double(row.aggregate.totalTokens)
      }
      return Double(max(row.aggregate.modelRequestCount, row.performance.providerRequestCount))
    }
    let totalMetric = rows.reduce(0.0) { $0 + metricValue($1) }

    return UsageAnalyticsSectionCard(title: title, symbol: symbol) {
      VStack(spacing: 0) {
        ForEach(Array(rows.enumerated()), id: \.element.id) { index, row in
          let share = totalMetric > 0 && rows.count > 1 ? metricValue(row) / totalMetric : 0
          UsageAnalyticsRankedRow(
            title: displayName(row.id),
            aggregate: row.aggregate,
            performance: row.performance,
            share: share,
            tint: UsageAnalyticsPalette.color(at: index, accent: theme.accentColor)
          )

          if row.id != rows.last?.id {
            Divider()
              .overlay(theme.borderColor.opacity(0.55))
          }
        }
      }
    }
  }

  private func hasTelemetryActivity(_ performance: TelemetryPerformanceAggregate) -> Bool {
    performance.providerRequestCount > 0
      || performance.toolCallCount > 0
      || performance.mcpRequestCount > 0
  }

  private func ensureAnalyticsModel() -> UsageAnalyticsModel {
    if let analytics { return analytics }
    let created = UsageAnalyticsModel(
      conversationStore: model.conversationStore,
      providerWorkspace: model.providerWorkspace,
      telemetryRecorder: model.telemetryRecorder
    )
    analytics = created
    return created
  }

  private func loadConversation(retry: Bool) async {
    let store = ensureAnalyticsModel()
    let accounts = model.providers.accounts
    let modelsByAccount = model.providers.modelsByAccount
    await store.loadConversation(
      conversation,
      accounts: accounts.isEmpty ? nil : accounts,
      modelsByAccount: modelsByAccount.isEmpty ? nil : modelsByAccount,
      retry: retry
    )
  }
}
