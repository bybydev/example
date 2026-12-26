import Foundation
import Testing

@testable import BYOKchatProviderCore

@Suite("Shared usage analytics time series and formatting")
struct UsageAnalyticsTimeSeriesAndFormattingTests {
  @Test("Time-series builder supports adaptive granularities and compact iOS maxAxisTicks")
  func adaptiveGranularitiesAndCompactTicks() {
    var calendar = Calendar(identifier: .gregorian)
    calendar.timeZone = TimeZone(secondsFromGMT: 0)!
    let reference = calendar.date(from: DateComponents(year: 2026, month: 11, day: 25, hour: 15))!

    func makeChat(dates: [Date]) -> ChatConversation {
      let messages = dates.map { date in
        ChatMessage(
          role: .assistant,
          content: "Reply",
          createdAt: date,
          updatedAt: date,
          status: .complete,
          providerID: BuiltInProviders.openAIID,
          modelID: ModelID(rawValue: "gpt-4o"),
          usage: ProviderUsage(inputTokens: 1_000, outputTokens: 500)
        )
      }
      return ChatConversation(
        title: "Series Test",
        createdAt: dates.first ?? reference,
        updatedAt: dates.last ?? reference,
        providerID: BuiltInProviders.openAIID,
        accountID: ProviderAccountID(rawValue: "acct-series"),
        modelID: ModelID(rawValue: "gpt-4o"),
        messages: messages
      )
    }

    // Today with compact 5 ticks keeps the standard 5-tick hourly layout.
    let todayCompact = UsageAnalyticsTimeSeriesBuilder.build(
      conversations: [makeChat(dates: [reference])],
      range: .today,
      reference: reference,
      calendar: calendar,
      maxAxisTicks: 5
    )
    #expect(todayCompact.granularity == .hourly)
    #expect(todayCompact.buckets.count == 24)
    #expect(todayCompact.axisTickIndices == [0, 6, 12, 18, 23])

    // Today with 4 max ticks caps hourly labels to 4 evenly spaced ticks.
    let todayTight = UsageAnalyticsTimeSeriesBuilder.build(
      conversations: [makeChat(dates: [reference])],
      range: .today,
      reference: reference,
      calendar: calendar,
      maxAxisTicks: 4
    )
    #expect(todayTight.axisTickIndices.count == 4)
    #expect(todayTight.axisTickIndices.first == 0)
    #expect(todayTight.axisTickIndices.last == 23)

    // 7D always shows all 7 weekday ticks.
    let sevenDay = UsageAnalyticsTimeSeriesBuilder.build(
      conversations: [makeChat(dates: [reference])],
      range: .sevenDays,
      reference: reference,
      calendar: calendar,
      maxAxisTicks: 5
    )
    #expect(sevenDay.granularity == .daily)
    #expect(sevenDay.buckets.count == 7)
    #expect(sevenDay.axisTickIndices == [0, 1, 2, 3, 4, 5, 6])

    // 30D with compact maxAxisTicks == 5 caps ticks at 5 ending on the final bucket.
    let thirtyDay = UsageAnalyticsTimeSeriesBuilder.build(
      conversations: [makeChat(dates: [reference])],
      range: .thirtyDays,
      reference: reference,
      calendar: calendar,
      maxAxisTicks: 5
    )
    #expect(thirtyDay.granularity == .daily)
    #expect(thirtyDay.buckets.count == 30)
    #expect(thirtyDay.axisTickIndices.count == 5)
    #expect(thirtyDay.axisTickIndices.first == 0)
    #expect(thirtyDay.axisTickIndices.last == 29)

    // Month starts at the 1st of the calendar month.
    let monthSeries = UsageAnalyticsTimeSeriesBuilder.build(
      conversations: [makeChat(dates: [reference])],
      range: .month,
      reference: reference,
      calendar: calendar,
      maxAxisTicks: 5
    )
    #expect(monthSeries.granularity == .daily)
    #expect(monthSeries.buckets.count == 25)
    #expect(monthSeries.axisTickIndices.count <= 5)

    // All Time spanning 3 years rolls up to quarterly buckets.
    let threeYearsAgo = calendar.date(byAdding: .year, value: -3, to: reference)!
    let allSeries = UsageAnalyticsTimeSeriesBuilder.build(
      conversations: [makeChat(dates: [threeYearsAgo, reference])],
      range: .all,
      reference: reference,
      calendar: calendar,
      maxAxisTicks: 5
    )
    #expect(allSeries.granularity == .quarterly)
    #expect(allSeries.activeBucketCount == 2)
    #expect(allSeries.axisTickIndices.count <= 5)
  }

  @Test("Shared formatting resolves display names, acronyms, finish reasons, and context windows")
  func sharedFormattingParity() {
    let accountID = ProviderAccountID(rawValue: "acct-shared")
    let modelID = ModelID(rawValue: "custom/model-z")
    let account = ProviderAccount(
      kind: .openAICompatible,
      id: accountID,
      providerID: ProviderID(rawValue: "550e8400-e29b-41d4-a716-446655440000"),
      label: "Local Gateway"
    )
    let discovered = AccountModelRecord(
      accountID: accountID,
      model: ProviderModel(
        providerID: account.providerID,
        id: modelID,
        displayName: "Model Z Pro",
        contextWindow: 64_000
      ),
      isManual: false
    )

    let index = UsageAnalyticsFormatting.buildModelDisplayNameIndex(
      modelsByAccount: [accountID: [discovered]]
    )
    #expect(index["custom/model-z"] == "Model Z Pro")
    #expect(
      UsageAnalyticsFormatting.providerDisplayName(
        "550E8400-E29B-41D4-A716-446655440000",
        accounts: [account]
      ) == "Local Gateway"
    )
    #expect(
      UsageAnalyticsFormatting.errorTitle("https-oauth-tls_eof") == "HTTPS OAuth TLS EOF"
    )
    #expect(UsageAnalyticsFormatting.finishReasonTitle("max_tokens") == "Max tokens reached")

    let assistant = ChatMessage(
      id: "msg-ctx",
      role: .assistant,
      content: "Done",
      status: .complete,
      providerID: account.providerID,
      accountID: accountID,
      modelID: modelID,
      usage: ProviderUsage(inputTokens: 16_000, outputTokens: 500)
    )
    let conversation = ChatConversation(
      id: "chat-ctx",
      title: "Gateway Chat",
      providerID: account.providerID,
      accountID: accountID,
      modelID: modelID,
      messages: [assistant],
      lastContextOmittedMessageCount: 2
    )

    let context = UsageAnalyticsFormatting.conversationContextUsage(
      conversation: conversation,
      telemetryEvents: [],
      accounts: [account],
      modelsByAccount: [accountID: [discovered]]
    )
    #expect(context?.usedInputTokens == 16_000)
    #expect(context?.contextWindow == 64_000)
    #expect(context?.fillFraction == 0.25)
    #expect(context?.omittedMessageCount == 2)
    #expect(context?.isEstimated == false)
  }

  @Test func tokenMixSubtractsCachedAndReasoningWithoutDoubleCounting() {
    var reasoningAggregate = ChatUsageAggregate()
    reasoningAggregate.inputTokens = 1_000
    reasoningAggregate.cachedInputTokens = 400
    reasoningAggregate.cacheWriteTokens = 100
    reasoningAggregate.outputTokens = 500
    reasoningAggregate.reasoningTokens = 300

    let mix = UsageAnalyticsTokenMix(aggregate: reasoningAggregate)
    #expect(mix.freshInputTokens == 600)
    #expect(mix.cachedInputTokens == 400)
    #expect(mix.answerOutputTokens == 200)
    #expect(mix.reasoningTokens == 300)
    #expect(mix.cacheWriteTokens == 100)
    #expect(mix.totalTokens == 1_500)
    #expect(mix.totalTokens == reasoningAggregate.totalTokens)
    #expect(mix.outputRowLabel == "Answer Output")
    #expect(mix.cacheHitRate == 0.4)
    #expect(abs(mix.share(for: mix.freshInputTokens) - 0.4) < 0.0001)
    #expect(abs(mix.share(for: mix.answerOutputTokens) - (200.0 / 1_500.0)) < 0.0001)
    #expect(abs(mix.share(for: mix.reasoningTokens) - 0.2) < 0.0001)

    var plainAggregate = ChatUsageAggregate()
    plainAggregate.inputTokens = 500
    plainAggregate.outputTokens = 250
    let plainMix = UsageAnalyticsTokenMix(aggregate: plainAggregate)
    #expect(plainMix.outputRowLabel == "Output")
    #expect(plainMix.answerOutputTokens == 250)
    #expect(plainMix.reasoningTokens == 0)
    #expect(plainMix.cacheHitRate == nil)
    #expect(plainMix.totalTokens == 750)
  }
}
