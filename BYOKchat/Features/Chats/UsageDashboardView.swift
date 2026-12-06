import AppFoundation
import BYOKchatProviderCore
import Foundation
import SwiftUI

private enum UsageAnalyticsBreakdownTab: String, CaseIterable, Identifiable {
  case models = "Models"
  case providers = "Providers"

  var id: String { rawValue }
}

struct UsageDashboardView: View {
  let conversations: [ChatConversation]

  /// Set when this renders as the app's main screen (drawer Analytics
  /// destination): shows a leading sidebar-hamburger button and relies on the
  /// ambient navigation stack. When nil, wraps itself in a NavigationStack with
  /// a Done button.
  var openSidebar: (() -> Void)? = nil

  @Environment(\.dismiss) private var dismiss
  @Environment(PurchaseManager.self) private var purchaseManager
  @Environment(AppModel.self) private var model
  @Environment(\.appFoundationTheme) private var theme

  @State private var analytics: UsageAnalyticsModel?
  @State private var range: UsageRange = .today
  @State private var chartMetric: UsageAnalyticsChartMetric = .spend
  @State private var breakdownTab: UsageAnalyticsBreakdownTab = .models
  @State private var showAllBreakdownRows = false
  @State private var showAllErrors = false
  @State private var showBudgetEditor = false
  @State private var confirmClearTelemetry = false
  @State private var showProUpsell = false
  @State private var didTrackOpening = false
  @State private var lastLoadedCorpusSignature: CorpusSignature?

  @AppStorage("byokchat.usage.monthlyBudgetUSD") private var monthlyBudgetUSD = 0.0
  @AppStorage("byokchat.usage.budgetWarningFraction") private var budgetWarningFraction = 0.8

  private struct CorpusSignature: Equatable {
    let conversationCount: Int
    let totalMessageCount: Int
    let latestConversationUpdate: Date?
  }

  private struct DashboardReloadKey: Equatable {
    let range: UsageRange
    let hasPro: Bool
    let corpus: CorpusSignature
  }

  private static let heroColumns = [
    GridItem(.flexible(), spacing: 10, alignment: .top),
    GridItem(.flexible(), spacing: 10, alignment: .top),
  ]

  private var corpusSignature: CorpusSignature {
    CorpusSignature(
      conversationCount: conversations.count,
      totalMessageCount: conversations.reduce(0) { $0 + $1.messages.count },
      latestConversationUpdate: conversations.map(\.updatedAt).max()
    )
  }

  /// This value, not the raw picker state, drives all aggregates and details.
  /// It prevents stale selections from exposing history after Pro expires.
  private var accessibleRange: UsageRange {
    range.accessible(hasPro: purchaseManager.hasPro)
  }

  private var reloadKey: DashboardReloadKey {
    DashboardReloadKey(
      range: accessibleRange,
      hasPro: purchaseManager.hasPro,
      corpus: corpusSignature
    )
  }

  private var showsRangeSwitchSkeleton: Bool {
    guard let analytics else { return false }
    return analytics.hasLoaded && analytics.isLoading && analytics.loadedRange != accessibleRange
  }

  init(
    conversations: [ChatConversation],
    openSidebar: (() -> Void)? = nil
  ) {
    self.conversations = conversations
    self.openSidebar = openSidebar
  }

  var body: some View {
    Group {
      if openSidebar != nil {
        dashboard
      } else {
        NavigationStack {
          dashboard
        }
      }
    }
  }

  private var dashboard: some View {
    ScrollView {
      VStack(alignment: .leading, spacing: 14) {
        UsageAnalyticsRangeBar(
          selectedRange: accessibleRange,
          hasPro: purchaseManager.hasPro,
          onSelect: { selected in
            guard accessibleRange != selected else { return }
            range = selected
            BYOKAppAnalytics.track(.analyticsRangeSelected, dimension: .init(range: selected))
          },
          onLockedSelect: { _ in
            showProUpsell = true
          }
        )

        if let analytics, analytics.hasLoaded {
          if showsRangeSwitchSkeleton {
            UsageAnalyticsOverviewSkeleton(
              subtitle: "Loading usage and spend for \(accessibleRange.label.lowercased())…"
            )
          } else {
            overviewContent(analytics)
          }
        } else {
          UsageAnalyticsOverviewSkeleton(
            subtitle: "Loading usage and spend for \(accessibleRange.label.lowercased())…"
          )
        }
      }
      .padding(.horizontal, 16)
      .padding(.vertical, 12)
      .frame(maxWidth: .infinity, alignment: .topLeading)
    }
    .refreshable {
      await loadOverview(retry: false, forceCorpusReload: true)
    }
    .foregroundStyle(theme.primaryForegroundColor)
    .background(AppThemeBackground(theme: theme))
    .navigationTitle("Analytics")
    .navigationBarTitleDisplayMode(.inline)
    .toolbar {
      if openSidebar != nil {
        ToolbarItem(placement: .cancellationAction) {
          Button("Open Sidebar", systemImage: "text.alignleft") { openSidebar?() }
            .labelStyle(.iconOnly)
            .accessibilityLabel("Open sidebar")
        }
      } else {
        ToolbarItem(placement: .confirmationAction) {
          Button("Done") { dismiss() }
        }
      }
    }
    .task(id: reloadKey) {
      if !didTrackOpening {
        didTrackOpening = true
        BYOKAppAnalytics.track(.featureOpened, dimension: .analytics)
      }
      let shouldReloadCorpus = lastLoadedCorpusSignature != corpusSignature
      await loadOverview(retry: false, forceCorpusReload: shouldReloadCorpus)
    }
    .onChange(of: range) { oldRange, newRange in
      guard oldRange != newRange else { return }
      showAllBreakdownRows = false
      showAllErrors = false
    }
    .onChange(of: breakdownTab) { _, _ in
      showAllBreakdownRows = false
    }
    .onChange(of: purchaseManager.hasPro) { _, hasPro in
      if !hasPro { range = .today }
    }
    .sheet(isPresented: $showProUpsell) {
      BYOKProUpsellFlow(feature: .analytics)
    }
    .sheet(isPresented: $showBudgetEditor) {
      UsageAnalyticsBudgetEditorSheet(
        monthlyBudgetUSD: $monthlyBudgetUSD,
        budgetWarningFraction: $budgetWarningFraction
      )
    }
    .confirmationDialog(
      "Clear local telemetry?",
      isPresented: $confirmClearTelemetry,
      titleVisibility: .visible
    ) {
      Button("Clear Local Telemetry", role: .destructive) {
        Task { await clearTelemetry() }
      }
      Button("Cancel", role: .cancel) {}
    } message: {
      Text("Removes locally stored performance and reliability events and daily rollups. Saved chat history, usage, and spend are unaffected.")
    }
  }

  // MARK: - Overview Dashboard Content

  @ViewBuilder
  private func overviewContent(_ analytics: UsageAnalyticsModel) -> some View {
    let snapshot = analytics.overviewSnapshot
    let budget = analytics.budgetSnapshot
    let aggregate = snapshot.aggregate
    let series = analytics.overviewTimeSeries

    overviewHeroStrip(snapshot: snapshot, budget: budget, series: series)

    UsageAnalyticsActivityChartCard(
      series: series,
      metric: $chartMetric
    )

    breakdownMixCard(snapshot: snapshot, analytics: analytics)

    UsageAnalyticsTokenMixCard(aggregate: aggregate)

    if analytics.overviewTelemetryUnavailable {
      UsageAnalyticsUnavailableCard(
        isDisabled: analytics.isLoading || analytics.isClearingTelemetry
      ) {
        Task { await loadOverview(retry: true, forceCorpusReload: false) }
      }
    } else {
      UsageAnalyticsPerformanceCard(
        performance: snapshot.performance,
        failures: snapshot.failureBreakdown,
        includeToolAndMCP: true,
        showAllErrors: $showAllErrors
      )
    }

    if !snapshot.conversationBreakdown.isEmpty {
      topChatsCard(
        snapshot.conversationBreakdown,
        overallSpend: aggregate.costUSD,
        analytics: analytics
      )
    } else {
      emptyTopChatsCard
    }

    budgetCard(budget.aggregate)

    localAnalyticsCard(analytics)

    Label(usageHistoryFootnote(aggregate), systemImage: "info.circle")
      .font(.caption)
      .foregroundStyle(theme.secondaryForegroundColor)
      .fixedSize(horizontal: false, vertical: true)
      .padding(.horizontal, 2)
      .padding(.bottom, 8)
  }

  // MARK: - 2x2 Hero Strip

  private func overviewHeroStrip(
    snapshot: UsageAnalyticsSnapshot,
    budget: UsageAnalyticsSnapshot,
    series: UsageAnalyticsTimeSeries
  ) -> some View {
    let aggregate = snapshot.aggregate
    let performance = snapshot.performance

    let spendSubtitle: String = {
      if monthlyBudgetUSD > 0 {
        let pct = usagePercent(
          UsageBudgetEvaluator.progress(spent: budget.aggregate.costUSD, monthlyBudgetUSD: monthlyBudgetUSD)
        )
        return "\(pct) of \(usageFormatUSD(Decimal(monthlyBudgetUSD))) mo budget"
      }
      if series.hasKnownSpend && series.buckets.count > 1 {
        let avg = usageFormatUSD(Decimal(series.averageValue(for: .spend)))
        return "\(avg)/\(series.granularity.singularUnit) avg"
      }
      return "\(accessibleRange.label) total"
    }()

    let budgetWarned = UsageBudgetEvaluator.warningReached(
      spent: budget.aggregate.costUSD,
      monthlyBudgetUSD: monthlyBudgetUSD,
      warningFraction: budgetWarningFraction
    )
    let spendAccentColor: Color = budgetWarned ? .orange : theme.accentColor

    let tokensSubtitle: String = {
      var parts = [
        "\(usageCompactTokens(aggregate.inputTokens)) in",
        "\(usageCompactTokens(aggregate.outputTokens)) out",
      ]
      if aggregate.cachedInputTokens > 0 && aggregate.inputTokens > 0 {
        let rate = min(max(Double(aggregate.cachedInputTokens) / Double(aggregate.inputTokens), 0), 1)
        parts.append("\(usagePercent(rate)) cached")
      }
      return parts.joined(separator: " · ")
    }()

    let requestsSubtitle: String = {
      var parts = [
        "\(snapshot.activeConversationCount) chat\(snapshot.activeConversationCount == 1 ? "" : "s")"
      ]
      if aggregate.toolCallCount > 0 {
        parts.append("\(aggregate.toolCallCount.formatted()) tools")
      }
      return parts.joined(separator: " · ")
    }()

    let healthValue: String = {
      if let rate = performance.providerSuccessRate {
        return usagePercent(rate)
      }
      if let ttft = performance.medianTTFTMilliseconds {
        return usageDuration(ttft)
      }
      return "—"
    }()

    let healthSubtitle: String = {
      var parts: [String] = []
      if let ttft = performance.medianTTFTMilliseconds {
        parts.append("\(usageDuration(ttft)) TTFT")
      }
      if let speed = performance.medianOutputTokensPerSecond {
        parts.append(usageRate(speed))
      }
      if parts.isEmpty {
        return performance.providerRequestCount > 0
          ? "\(performance.providerRequestCount.formatted()) tracked"
          : "No recent telemetry"
      }
      return parts.joined(separator: " · ")
    }()

    let healthTint: Color = {
      guard let rate = performance.providerSuccessRate else { return theme.secondaryForegroundColor }
      if rate >= 0.98 { return .green }
      if rate >= 0.90 { return .orange }
      return .red
    }()

    return LazyVGrid(columns: Self.heroColumns, spacing: 10) {
      UsageAnalyticsHeroCard(
        title: "Spend",
        value: usageAggregateCostText(aggregate),
        subtitle: spendSubtitle,
        symbol: "dollarsign.circle",
        tint: spendAccentColor
      )
      UsageAnalyticsHeroCard(
        title: "Tokens",
        value: usageCompactTokens(aggregate.totalTokens),
        subtitle: tokensSubtitle,
        symbol: "sum",
        tint: .teal
      )
      UsageAnalyticsHeroCard(
        title: "Requests",
        value: aggregate.modelRequestCount.formatted(),
        subtitle: requestsSubtitle,
        symbol: "arrow.up.arrow.down",
        tint: .indigo
      )
      UsageAnalyticsHeroCard(
        title: "Reliability",
        value: healthValue,
        subtitle: healthSubtitle,
        symbol: "checkmark.shield",
        tint: healthTint
      )
    }
  }

  // MARK: - Model & Provider Share Card

  private func breakdownMixCard(
    snapshot: UsageAnalyticsSnapshot,
    analytics: UsageAnalyticsModel
  ) -> some View {
    let rows = breakdownTab == .models ? snapshot.modelBreakdown : snapshot.providerBreakdown
    let resolveName: (String) -> String = breakdownTab == .models
      ? { analytics.overviewModelDisplayName(for: $0) }
      : { analytics.overviewProviderDisplayName(for: $0) }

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
    let topLimit = 5
    let visibleRows = showAllBreakdownRows ? rows : Array(rows.prefix(topLimit))
    let hiddenCount = max(0, rows.count - topLimit)

    let segments: [UsageAnalyticsBarSegment] = {
      var list = rows.prefix(topLimit).enumerated().map { index, row in
        UsageAnalyticsBarSegment(
          id: row.id,
          label: resolveName(row.id),
          value: metricValue(row),
          color: UsageAnalyticsPalette.color(at: index, accent: theme.accentColor)
        )
      }
      if rows.count > topLimit {
        let otherValue = rows.dropFirst(topLimit).reduce(0.0) { $0 + metricValue($1) }
        if otherValue > 0 {
          list.append(
            UsageAnalyticsBarSegment(
              id: "__other__",
              label: "Other",
              value: otherValue,
              color: theme.secondaryForegroundColor.opacity(0.45)
            )
          )
        }
      }
      return list
    }()

    return UsageAnalyticsCardContainer {
      HStack(spacing: 8) {
        Label(
          breakdownTab == .models ? "Model Share" : "Provider Share",
          systemImage: breakdownTab == .models ? "cpu" : "server.rack"
        )
        .font(.subheadline.weight(.semibold))
        .foregroundStyle(theme.primaryForegroundColor)
        .accessibilityAddTraits(.isHeader)

        Spacer(minLength: 8)

        HStack(spacing: 2) {
          ForEach(UsageAnalyticsBreakdownTab.allCases) { tab in
            let isSelected = breakdownTab == tab
            Button {
              breakdownTab = tab
            } label: {
              Text(tab.rawValue)
                .font(.caption.weight(isSelected ? .semibold : .medium))
                .foregroundStyle(isSelected ? theme.primaryForegroundColor : theme.secondaryForegroundColor)
                .padding(.horizontal, 9)
                .frame(height: 26)
                .background(
                  isSelected ? theme.elevatedSurfaceColor : Color.clear,
                  in: RoundedRectangle(cornerRadius: 6, style: .continuous)
                )
            }
            .buttonStyle(.plain)
          }
        }
        .padding(2)
        .background(
          theme.backgroundColor.opacity(0.65),
          in: RoundedRectangle(cornerRadius: 8, style: .continuous)
        )
        .overlay {
          RoundedRectangle(cornerRadius: 8, style: .continuous)
            .strokeBorder(theme.borderColor.opacity(0.8), lineWidth: 0.5)
        }
      }

      if rows.isEmpty {
        Text("Usage breakdown appears here after your first reply in this range.")
          .font(.footnote)
          .foregroundStyle(theme.secondaryForegroundColor)
          .padding(.vertical, 4)
      } else {
        UsageAnalyticsProportionalBar(segments: segments, height: 8)

        VStack(spacing: 0) {
          ForEach(Array(visibleRows.enumerated()), id: \.element.id) { index, row in
            let rowValue = metricValue(row)
            let share = totalMetric > 0 ? rowValue / totalMetric : 0
            let dotColor = index < topLimit
              ? UsageAnalyticsPalette.color(at: index, accent: theme.accentColor)
              : theme.secondaryForegroundColor.opacity(0.55)

            UsageAnalyticsRankedRow(
              title: resolveName(row.id),
              aggregate: row.aggregate,
              performance: row.performance,
              share: share,
              tint: dotColor
            )

            if row.id != visibleRows.last?.id {
              Divider()
                .overlay(theme.borderColor.opacity(0.55))
            }
          }
        }

        if hiddenCount > 0 {
          Button {
            showAllBreakdownRows.toggle()
          } label: {
            Text(showAllBreakdownRows ? "Show top \(topLimit)" : "Show all \(rows.count)")
              .font(.caption.weight(.medium))
              .foregroundStyle(theme.accentColor)
          }
          .buttonStyle(.plain)
          .padding(.top, 2)
        }
      }
    }
  }

  // MARK: - Top Chats Card

  private func topChatsCard(
    _ rows: [ConversationUsageBreakdown],
    overallSpend: Decimal,
    analytics: UsageAnalyticsModel
  ) -> some View {
    let topRows = Array(rows.prefix(5))
    let totalCost = NSDecimalNumber(decimal: overallSpend).doubleValue
    let totalTokens = rows.reduce(0) { $0 + $1.aggregate.totalTokens }

    return UsageAnalyticsCardContainer {
      HStack(spacing: 8) {
        Label("Top Chats", systemImage: "bubble.left.and.bubble.right")
          .font(.subheadline.weight(.semibold))
          .foregroundStyle(theme.primaryForegroundColor)
          .accessibilityAddTraits(.isHeader)

        Spacer(minLength: 8)

        if rows.count > 5 {
          NavigationLink {
            UsageAnalyticsAllChatsView(
              rows: rows,
              overallSpend: overallSpend,
              rangeLabel: accessibleRange.label,
              resolveConversation: { id in resolveConversation(for: id, analytics: analytics) }
            )
          } label: {
            Text("All \(rows.count)")
              .font(.caption.weight(.medium))
              .foregroundStyle(theme.accentColor)
          }
        }
      }

      VStack(spacing: 0) {
        ForEach(topRows) { item in
          let share = chatShare(item: item, totalCost: totalCost, totalTokens: totalTokens)

          if let conversation = resolveConversation(for: item.id, analytics: analytics) {
            NavigationLink {
              ConversationAnalyticsView(conversation: conversation, isModal: false)
            } label: {
              UsageAnalyticsTopChatRow(item: item, share: share, showChevron: true)
            }
            .buttonStyle(.plain)
          } else {
            UsageAnalyticsTopChatRow(item: item, share: share, showChevron: false)
          }

          if item.id != topRows.last?.id {
            Divider()
              .overlay(theme.borderColor.opacity(0.55))
          }
        }
      }
    }
  }

  private var emptyTopChatsCard: some View {
    UsageAnalyticsSectionCard(title: "Top Chats", symbol: "bubble.left.and.bubble.right") {
      Text("Your highest-usage conversations in this range will appear here.")
        .font(.footnote)
        .foregroundStyle(theme.secondaryForegroundColor)
        .padding(.vertical, 4)
    }
  }

  // MARK: - Monthly Budget Card

  private func budgetCard(_ aggregate: ChatUsageAggregate) -> some View {
    let progress = UsageBudgetEvaluator.progress(
      spent: aggregate.costUSD,
      monthlyBudgetUSD: monthlyBudgetUSD
    )
    let warningReached = UsageBudgetEvaluator.warningReached(
      spent: aggregate.costUSD,
      monthlyBudgetUSD: monthlyBudgetUSD,
      warningFraction: budgetWarningFraction
    )

    return UsageAnalyticsCardContainer {
      HStack(spacing: 8) {
        Label("Monthly Budget", systemImage: "gauge.with.needle")
          .font(.subheadline.weight(.semibold))
          .foregroundStyle(theme.primaryForegroundColor)
          .accessibilityAddTraits(.isHeader)

        Spacer(minLength: 8)

        Button(monthlyBudgetUSD > 0 ? "Edit" : "Set Limit") {
          showBudgetEditor = true
        }
        .font(.caption.weight(.semibold))
        .foregroundStyle(theme.accentColor)
        .buttonStyle(.plain)
      }

      if monthlyBudgetUSD > 0 {
        UsageAnalyticsLabeledRow(
          "Limit",
          value: "\(usageFormatUSD(Decimal(monthlyBudgetUSD))) · warn at \(usagePercent(budgetWarningFraction))"
        )

        ProgressView(value: progress)
          .tint(progress >= 1 ? .red : (warningReached ? .orange : theme.accentColor))

        UsageAnalyticsLabeledRow(
          purchaseManager.hasPro ? "This Month" : "Today Only",
          value: "\(usageAggregateCostText(aggregate)) (\(usagePercent(progress)))"
        )

        if warningReached {
          Label("Budget warning threshold reached", systemImage: "exclamationmark.triangle.fill")
            .font(.caption.weight(.medium))
            .foregroundStyle(.orange)
        }
      } else {
        Text("Set a local monthly spend target to track budget usage and receive an on-screen warning.")
          .font(.footnote)
          .foregroundStyle(theme.secondaryForegroundColor)
      }

      Text(
        purchaseManager.hasPro
          ? "Local warning only; does not set provider spending caps or track other apps."
          : "Free evaluates today's saved usage only. Pro includes the full calendar month."
      )
      .font(.caption2)
      .foregroundStyle(theme.secondaryForegroundColor.opacity(0.85))
      .fixedSize(horizontal: false, vertical: true)
    }
  }

  // MARK: - Local Telemetry Card

  private func localAnalyticsCard(_ analytics: UsageAnalyticsModel) -> some View {
    UsageAnalyticsSectionCard(title: "Local Telemetry", symbol: "internaldrive") {
      VStack(alignment: .leading, spacing: 8) {
        if analytics.overviewTelemetryUnavailable {
          UsageAnalyticsLabeledRow("Telemetry", value: "Unavailable")
        } else {
          UsageAnalyticsLabeledRow("Detailed Events", value: analytics.telemetryEvents.count.formatted())
          if analytics.statistics.rollupRowCount > 0 {
            UsageAnalyticsLabeledRow("Daily Rollups", value: analytics.statistics.rollupRowCount.formatted())
          }
        }

        if analytics.statistics.databaseBytes > 0 {
          UsageAnalyticsLabeledRow(
            "Database Size",
            value: ByteCountFormatter.string(
              fromByteCount: analytics.statistics.databaseBytes,
              countStyle: .file
            )
          )
        }

        if analytics.statistics.eventCount > 0
          || analytics.statistics.rollupRowCount > 0
          || analytics.overviewTelemetryUnavailable
        {
          Button("Clear Local Telemetry", role: .destructive) {
            confirmClearTelemetry = true
          }
          .font(.subheadline.weight(.medium))
          .disabled(analytics.isLoading || analytics.isClearingTelemetry)
          .padding(.top, 2)
        }

        Text(telemetryFootnote(for: analytics))
          .font(.caption2)
          .foregroundStyle(theme.secondaryForegroundColor.opacity(0.85))
          .fixedSize(horizontal: false, vertical: true)
      }
    }
  }

  // MARK: - Helpers & Loading

  private func telemetryFootnote(for analytics: UsageAnalyticsModel) -> String {
    if !purchaseManager.hasPro {
      return "Only today's local telemetry is shown. Historical ranges require Pro. Detailed events are kept for up to 30 days and summarized into lightweight daily rollups for long-term history."
    }
    if analytics.telemetryEvents.count >= TelemetryStoreConfiguration.maximumRecentEventQueryCount {
      let queryLimit = TelemetryStoreConfiguration.maximumRecentEventQueryCount.formatted()
      return "Recent performance uses up to \(queryLimit) detailed events in this range plus archived daily rollups. Raw telemetry is device-local, and saved chat usage remains available from message history."
    }
    return "Detailed telemetry is kept on device for up to 30 days and automatically summarized into daily rollups before pruning. Chat usage and spend remain available from message history even if telemetry is cleared."
  }

  private func chatShare(
    item: ConversationUsageBreakdown,
    totalCost: Double,
    totalTokens: Int
  ) -> Double {
    if totalCost > 0 && item.aggregate.hasKnownCost {
      return min(max(NSDecimalNumber(decimal: item.aggregate.costUSD).doubleValue / totalCost, 0), 1)
    }
    if totalTokens > 0 {
      return min(max(Double(item.aggregate.totalTokens) / Double(totalTokens), 0), 1)
    }
    return 0
  }

  private func resolveConversation(
    for id: ConversationID,
    analytics: UsageAnalyticsModel
  ) -> ChatConversation? {
    analytics.conversation(for: id) ?? conversations.first(where: { $0.id == id })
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

  private func loadOverview(retry: Bool, forceCorpusReload: Bool) async {
    let store = ensureAnalyticsModel()
    let signature = corpusSignature
    await store.load(
      range: accessibleRange,
      hasPro: purchaseManager.hasPro,
      retry: retry,
      reloadCorpus: forceCorpusReload || !store.hasLoaded
    )
    if store.hasLoaded {
      lastLoadedCorpusSignature = signature
    }
  }

  private func clearTelemetry() async {
    let store = ensureAnalyticsModel()
    await store.clearTelemetry(range: accessibleRange, hasPro: purchaseManager.hasPro)
    lastLoadedCorpusSignature = corpusSignature
  }
}

// MARK: - Searchable All Chats Breakdown Screen

struct UsageAnalyticsAllChatsView: View {
  let rows: [ConversationUsageBreakdown]
  let overallSpend: Decimal
  let rangeLabel: String
  let resolveConversation: (ConversationID) -> ChatConversation?

  @Environment(\.appFoundationTheme) private var theme
  @State private var searchText = ""

  private var filteredRows: [ConversationUsageBreakdown] {
    let query = searchText.trimmingCharacters(in: .whitespacesAndNewlines)
    guard !query.isEmpty else { return rows }
    return rows.filter { $0.title.localizedCaseInsensitiveContains(query) }
  }

  private var totalCost: Double {
    NSDecimalNumber(decimal: overallSpend).doubleValue
  }

  private var totalTokens: Int {
    rows.reduce(0) { $0 + $1.aggregate.totalTokens }
  }

  var body: some View {
    Group {
      if filteredRows.isEmpty {
        if searchText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
          ContentUnavailableView(
            "No Chats",
            systemImage: "bubble.left.and.bubble.right",
            description: Text("No active chats were recorded in \(rangeLabel).")
          )
        } else {
          ContentUnavailableView.search(text: searchText)
        }
      } else {
        List {
          ForEach(filteredRows) { item in
            let share = chatShare(for: item)
            if let conversation = resolveConversation(item.id) {
              NavigationLink {
                ConversationAnalyticsView(conversation: conversation, isModal: false)
              } label: {
                UsageAnalyticsTopChatRow(item: item, share: share, showChevron: false)
              }
              .listRowBackground(theme.surfaceColor)
            } else {
              UsageAnalyticsTopChatRow(item: item, share: share, showChevron: false)
                .listRowBackground(theme.surfaceColor)
            }
          }
        }
        .listStyle(.plain)
        .scrollContentBackground(.hidden)
      }
    }
    .foregroundStyle(theme.primaryForegroundColor)
    .background(AppThemeBackground(theme: theme))
    .navigationTitle("Chats · \(rangeLabel)")
    .navigationBarTitleDisplayMode(.inline)
    .searchable(text: $searchText, prompt: "Search chats")
  }

  private func chatShare(for item: ConversationUsageBreakdown) -> Double {
    if totalCost > 0 && item.aggregate.hasKnownCost {
      return min(max(NSDecimalNumber(decimal: item.aggregate.costUSD).doubleValue / totalCost, 0), 1)
    }
    if totalTokens > 0 {
      return min(max(Double(item.aggregate.totalTokens) / Double(totalTokens), 0), 1)
    }
    return 0
  }
}
