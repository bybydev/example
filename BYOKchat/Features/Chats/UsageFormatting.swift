import BYOKchatProviderCore
import Foundation

nonisolated func usageDisplayName(
  _ raw: String,
  accounts: [ProviderAccount] = [],
  fallbackLabel: String? = nil
) -> String {
  UsageAnalyticsFormatting.providerDisplayName(
    raw,
    accounts: accounts,
    fallbackLabel: fallbackLabel
  )
}

nonisolated func usageRequestCountLabel(_ count: Int) -> String {
  UsageAnalyticsFormatting.requestCountLabel(count)
}

nonisolated func usageTokenCount(_ value: Int) -> String {
  UsageAnalyticsFormatting.tokenCount(value)
}

nonisolated func usageCompactTokens(_ value: Int) -> String {
  UsageAnalyticsFormatting.compactTokens(value)
}

nonisolated func usageCachedTokensWithRate(
  cached: Int,
  input: Int,
  compact: Bool = true
) -> String {
  UsageAnalyticsFormatting.cachedTokensWithRate(cached: cached, input: input, compact: compact)
}

nonisolated func usageFinishReasonTitle(_ raw: String) -> String {
  UsageAnalyticsFormatting.finishReasonTitle(raw)
}

nonisolated func usagePricePerMillion(_ perToken: Decimal) -> String {
  UsageAnalyticsFormatting.pricePerMillion(perToken)
}

nonisolated func usageAggregateCostText(_ aggregate: ChatUsageAggregate) -> String {
  UsageAnalyticsFormatting.aggregateCostText(aggregate)
}

nonisolated func usageFormatUSD(_ cost: Decimal) -> String {
  UsageAnalyticsFormatting.formatUSD(cost)
}

nonisolated func usageDuration(_ milliseconds: Double?) -> String {
  UsageAnalyticsFormatting.duration(milliseconds)
}

nonisolated func usageRate(_ value: Double?) -> String {
  UsageAnalyticsFormatting.rate(value)
}

nonisolated func usagePercent(_ value: Double?) -> String {
  UsageAnalyticsFormatting.percent(value)
}

nonisolated func usageCategoryTitle(_ category: TelemetryCategory) -> String {
  UsageAnalyticsFormatting.categoryTitle(category)
}

nonisolated func usageErrorTitle(_ raw: String) -> String {
  UsageAnalyticsFormatting.errorTitle(raw)
}

nonisolated func usageHistoryFootnote(_ aggregate: ChatUsageAggregate) -> String {
  UsageAnalyticsFormatting.historyFootnote(aggregate)
}
