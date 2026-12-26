import Foundation

// MARK: - Chart Metric & Adaptive Time-Series Model

public enum UsageAnalyticsChartMetric: String, CaseIterable, Identifiable, Sendable {
  case spend = "Spend"
  case tokens = "Tokens"
  case requests = "Requests"

  public var id: String { rawValue }
}

public enum UsageAnalyticsChartGranularity: String, Equatable, Sendable {
  case hourly
  case daily
  case weekly
  case monthly
  case quarterly

  public var singularUnit: String {
    switch self {
    case .hourly: "hour"
    case .daily: "day"
    case .weekly: "week"
    case .monthly: "month"
    case .quarterly: "quarter"
    }
  }

  public var pluralUnit: String {
    switch self {
    case .hourly: "hours"
    case .daily: "days"
    case .weekly: "weeks"
    case .monthly: "months"
    case .quarterly: "quarters"
    }
  }

  public var averageLabel: String {
    switch self {
    case .hourly: "Hourly avg"
    case .daily: "Daily avg"
    case .weekly: "Weekly avg"
    case .monthly: "Monthly avg"
    case .quarterly: "Quarterly avg"
    }
  }

  public var captionLabel: String {
    switch self {
    case .hourly: "By hour"
    case .daily: "By day"
    case .weekly: "By week"
    case .monthly: "By month"
    case .quarterly: "By quarter"
    }
  }
}

public struct UsageAnalyticsTimeBucket: Identifiable, Equatable, Sendable {
  public let index: Int
  public let startDate: Date
  public let endDate: Date
  public let axisLabel: String
  public let detailLabel: String
  public let costUSD: Double
  public let hasKnownCost: Bool
  public let totalTokens: Int
  public let inputTokens: Int
  public let outputTokens: Int
  public let cachedInputTokens: Int
  public let reasoningTokens: Int
  public let requestCount: Int

  public init(
    index: Int,
    startDate: Date,
    endDate: Date,
    axisLabel: String,
    detailLabel: String,
    costUSD: Double,
    hasKnownCost: Bool,
    totalTokens: Int,
    inputTokens: Int,
    outputTokens: Int,
    cachedInputTokens: Int,
    reasoningTokens: Int,
    requestCount: Int
  ) {
    self.index = index
    self.startDate = startDate
    self.endDate = endDate
    self.axisLabel = axisLabel
    self.detailLabel = detailLabel
    self.costUSD = costUSD
    self.hasKnownCost = hasKnownCost
    self.totalTokens = totalTokens
    self.inputTokens = inputTokens
    self.outputTokens = outputTokens
    self.cachedInputTokens = cachedInputTokens
    self.reasoningTokens = reasoningTokens
    self.requestCount = requestCount
  }

  public var id: Int { index }

  public var hasActivity: Bool {
    requestCount > 0 || totalTokens > 0 || costUSD > 0
  }

  public func value(for metric: UsageAnalyticsChartMetric) -> Double {
    switch metric {
    case .spend:
      max(0, costUSD)
    case .tokens:
      Double(max(0, totalTokens))
    case .requests:
      Double(max(0, requestCount))
    }
  }
}

public struct UsageAnalyticsTimeSeries: Equatable, Sendable {
  public let range: UsageAnalyticsRange
  public let granularity: UsageAnalyticsChartGranularity
  public let buckets: [UsageAnalyticsTimeBucket]
  public let axisTickIndices: [Int]
  public let activeBucketCount: Int

  public init(
    range: UsageAnalyticsRange,
    granularity: UsageAnalyticsChartGranularity,
    buckets: [UsageAnalyticsTimeBucket],
    axisTickIndices: [Int],
    activeBucketCount: Int
  ) {
    self.range = range
    self.granularity = granularity
    self.buckets = buckets
    self.axisTickIndices = axisTickIndices
    self.activeBucketCount = activeBucketCount
  }

  public static let empty = UsageAnalyticsTimeSeries(
    range: .today,
    granularity: .hourly,
    buckets: [],
    axisTickIndices: [],
    activeBucketCount: 0
  )

  public var hasAnyActivity: Bool {
    activeBucketCount > 0
  }

  public var hasKnownSpend: Bool {
    buckets.contains { $0.hasKnownCost && $0.costUSD > 0 }
  }

  public func peakBucket(for metric: UsageAnalyticsChartMetric) -> UsageAnalyticsTimeBucket? {
    buckets
      .filter { $0.value(for: metric) > 0 }
      .max { lhs, rhs in
        let l = lhs.value(for: metric)
        let r = rhs.value(for: metric)
        if l != r { return l < r }
        return lhs.index < rhs.index
      }
  }

  public func totalValue(for metric: UsageAnalyticsChartMetric) -> Double {
    buckets.reduce(0) { $0 + $1.value(for: metric) }
  }

  public func averageValue(for metric: UsageAnalyticsChartMetric) -> Double {
    guard !buckets.isEmpty else { return 0 }
    return totalValue(for: metric) / Double(buckets.count)
  }

  public func tickLabel(for index: Int) -> String? {
    guard buckets.indices.contains(index) else { return nil }
    return buckets[index].axisLabel
  }
}

// MARK: - Pure Adaptive Time-Series Builder

public enum UsageAnalyticsTimeSeriesBuilder {
  /// Builds an adaptively bucketed time series for any analytics range,
  /// keeping charts crisp and readable even across multi-month or multi-year
  /// "All Time" histories.
  public static func build(
    conversations: [ChatConversation],
    range: UsageAnalyticsRange,
    reference: Date = .now,
    calendar: Calendar = .current,
    maxAxisTicks: Int = 6
  ) -> UsageAnalyticsTimeSeries {
    let rangeStart = range.startDate(reference: reference)

    var messages: [ChatMessage] = []
    var earliestDate: Date?
    var latestDate: Date?

    for conversation in conversations {
      for message in conversation.messages {
        guard message.role == .assistant else { continue }
        let timestamp = message.updatedAt
        if let rangeStart, timestamp < rangeStart { continue }
        messages.append(message)
        if let currentMin = earliestDate {
          if timestamp < currentMin { earliestDate = timestamp }
        } else {
          earliestDate = timestamp
        }
        if let currentMax = latestDate {
          if timestamp > currentMax { latestDate = timestamp }
        } else {
          latestDate = timestamp
        }
      }
    }

    let granularity = resolveGranularity(
      range: range,
      earliestDate: earliestDate,
      latestDate: latestDate ?? reference,
      reference: reference,
      calendar: calendar
    )

    let boundaries = buildBoundaries(
      range: range,
      granularity: granularity,
      earliestDate: earliestDate,
      reference: reference,
      calendar: calendar
    )
    guard !boundaries.isEmpty else {
      return UsageAnalyticsTimeSeries(
        range: range,
        granularity: granularity,
        buckets: [],
        axisTickIndices: [],
        activeBucketCount: 0
      )
    }

    var aggregates = Array(repeating: ChatUsageAggregate(), count: boundaries.count)
    let bucketStartMap = Dictionary(
      boundaries.enumerated().map { ($0.element.start, $0.offset) },
      uniquingKeysWith: { first, _ in first }
    )

    for message in messages {
      let aligned = bucketStart(for: message.updatedAt, granularity: granularity, calendar: calendar)
      if let idx = bucketStartMap[aligned] {
        aggregates[idx].add(message)
      } else if let idx = boundaries.firstIndex(where: {
        message.updatedAt >= $0.start && message.updatedAt < $0.end
      }) {
        aggregates[idx].add(message)
      }
    }

    let spansMultipleYears: Bool = {
      guard let first = boundaries.first?.start, let last = boundaries.last?.start else { return false }
      return calendar.component(.year, from: first) != calendar.component(.year, from: last)
    }()

    var buckets: [UsageAnalyticsTimeBucket] = []
    buckets.reserveCapacity(boundaries.count)
    var activeCount = 0

    for (index, boundary) in boundaries.enumerated() {
      let agg = aggregates[index]
      let costUSD = agg.hasKnownCost ? NSDecimalNumber(decimal: agg.costUSD).doubleValue : 0
      let bucket = UsageAnalyticsTimeBucket(
        index: index,
        startDate: boundary.start,
        endDate: boundary.end,
        axisLabel: formatAxisLabel(
          start: boundary.start,
          granularity: granularity,
          range: range,
          spansMultipleYears: spansMultipleYears,
          calendar: calendar
        ),
        detailLabel: formatDetailLabel(
          start: boundary.start,
          end: boundary.end,
          granularity: granularity,
          spansMultipleYears: spansMultipleYears,
          calendar: calendar
        ),
        costUSD: costUSD,
        hasKnownCost: agg.hasKnownCost,
        totalTokens: agg.totalTokens,
        inputTokens: agg.inputTokens,
        outputTokens: agg.outputTokens,
        cachedInputTokens: agg.cachedInputTokens,
        reasoningTokens: agg.reasoningTokens,
        requestCount: agg.modelRequestCount
      )
      if bucket.hasActivity {
        activeCount += 1
      }
      buckets.append(bucket)
    }

    let ticks = axisTickIndices(
      count: buckets.count,
      granularity: granularity,
      maxTicks: maxAxisTicks
    )
    return UsageAnalyticsTimeSeries(
      range: range,
      granularity: granularity,
      buckets: buckets,
      axisTickIndices: ticks,
      activeBucketCount: activeCount
    )
  }

  public static func resolveGranularity(
    range: UsageAnalyticsRange,
    earliestDate: Date?,
    latestDate: Date,
    reference: Date,
    calendar: Calendar = .current
  ) -> UsageAnalyticsChartGranularity {
    switch range {
    case .today:
      return .hourly
    case .sevenDays, .thirtyDays, .month:
      return .daily
    case .all:
      guard let earliestDate else { return .daily }
      let end = max(latestDate, reference)
      let startDay = calendar.startOfDay(for: earliestDate)
      let endDay = calendar.startOfDay(for: end)
      let daySpan = max(0, calendar.dateComponents([.day], from: startDay, to: endDay).day ?? 0) + 1
      if daySpan <= 1 {
        return .hourly
      }
      if daySpan <= 45 {
        return .daily
      }
      if daySpan <= 180 {
        return .weekly
      }
      if daySpan <= 730 {
        return .monthly
      }
      return .quarterly
    }
  }

  public static func axisTickIndices(
    count: Int,
    granularity: UsageAnalyticsChartGranularity,
    maxTicks: Int = 6
  ) -> [Int] {
    guard count > 0 else { return [] }
    let cappedMaxTicks = max(2, maxTicks)
    if count <= 7 {
      return Array(0..<count)
    }
    if granularity == .hourly && count == 24 && cappedMaxTicks >= 5 {
      return [0, 6, 12, 18, 23]
    }

    let targetTickCount = min(cappedMaxTicks, count)
    let step = Double(count - 1) / Double(targetTickCount - 1)
    var indices: [Int] = []
    indices.reserveCapacity(targetTickCount)
    for i in 0..<targetTickCount {
      let candidate = Int((Double(i) * step).rounded())
      if indices.last != candidate {
        indices.append(candidate)
      }
    }
    if indices.last != count - 1 {
      indices[indices.count - 1] = count - 1
    }
    return indices
  }

  private struct BucketBoundary {
    let start: Date
    let end: Date
  }

  private static func buildBoundaries(
    range: UsageAnalyticsRange,
    granularity: UsageAnalyticsChartGranularity,
    earliestDate: Date?,
    reference: Date,
    calendar: Calendar
  ) -> [BucketBoundary] {
    let startAnchor: Date
    let endAnchor: Date

    switch range {
    case .today:
      startAnchor = calendar.startOfDay(for: reference)
      endAnchor = calendar.date(byAdding: .hour, value: 23, to: startAnchor) ?? reference
    case .sevenDays:
      let todayStart = calendar.startOfDay(for: reference)
      startAnchor = calendar.date(byAdding: .day, value: -6, to: todayStart) ?? todayStart
      endAnchor = todayStart
    case .thirtyDays:
      let todayStart = calendar.startOfDay(for: reference)
      startAnchor = calendar.date(byAdding: .day, value: -29, to: todayStart) ?? todayStart
      endAnchor = todayStart
    case .month:
      let monthStart = calendar.date(
        from: calendar.dateComponents([.year, .month], from: reference)
      ) ?? calendar.startOfDay(for: reference)
      startAnchor = monthStart
      endAnchor = calendar.startOfDay(for: reference)
    case .all:
      let todayStart = calendar.startOfDay(for: reference)
      if let earliestDate {
        if granularity == .hourly {
          startAnchor = calendar.startOfDay(for: earliestDate)
          endAnchor = calendar.date(byAdding: .hour, value: 23, to: startAnchor) ?? reference
        } else {
          startAnchor = bucketStart(for: earliestDate, granularity: granularity, calendar: calendar)
          endAnchor = bucketStart(for: max(earliestDate, todayStart), granularity: granularity, calendar: calendar)
        }
      } else {
        startAnchor = calendar.date(byAdding: .day, value: -6, to: todayStart) ?? todayStart
        endAnchor = todayStart
      }
    }

    var boundaries: [BucketBoundary] = []
    var cursor = bucketStart(for: startAnchor, granularity: granularity, calendar: calendar)
    let alignedEnd = bucketStart(for: endAnchor, granularity: granularity, calendar: calendar)

    // Safety cap prevents runaway loops on pathological timestamps (e.g. epoch 1970).
    let maxBuckets = 60
    while cursor <= alignedEnd, boundaries.count < maxBuckets {
      let next = nextBucketStart(after: cursor, granularity: granularity, calendar: calendar)
      guard next > cursor else { break }
      boundaries.append(BucketBoundary(start: cursor, end: next))
      cursor = next
    }
    return boundaries
  }

  private static func bucketStart(
    for date: Date,
    granularity: UsageAnalyticsChartGranularity,
    calendar: Calendar
  ) -> Date {
    switch granularity {
    case .hourly:
      let comps = calendar.dateComponents([.year, .month, .day, .hour], from: date)
      return calendar.date(from: comps) ?? date
    case .daily:
      return calendar.startOfDay(for: date)
    case .weekly:
      let comps = calendar.dateComponents([.yearForWeekOfYear, .weekOfYear], from: date)
      return calendar.date(from: comps) ?? calendar.startOfDay(for: date)
    case .monthly:
      let comps = calendar.dateComponents([.year, .month], from: date)
      return calendar.date(from: comps) ?? calendar.startOfDay(for: date)
    case .quarterly:
      let year = calendar.component(.year, from: date)
      let month = calendar.component(.month, from: date)
      let quarterStartMonth = ((month - 1) / 3) * 3 + 1
      let comps = DateComponents(year: year, month: quarterStartMonth, day: 1)
      return calendar.date(from: comps) ?? calendar.startOfDay(for: date)
    }
  }

  private static func nextBucketStart(
    after start: Date,
    granularity: UsageAnalyticsChartGranularity,
    calendar: Calendar
  ) -> Date {
    switch granularity {
    case .hourly:
      calendar.date(byAdding: .hour, value: 1, to: start) ?? start.addingTimeInterval(3_600)
    case .daily:
      calendar.date(byAdding: .day, value: 1, to: start) ?? start.addingTimeInterval(86_400)
    case .weekly:
      calendar.date(byAdding: .weekOfYear, value: 1, to: start) ?? start.addingTimeInterval(7 * 86_400)
    case .monthly:
      calendar.date(byAdding: .month, value: 1, to: start) ?? start.addingTimeInterval(30 * 86_400)
    case .quarterly:
      calendar.date(byAdding: .month, value: 3, to: start) ?? start.addingTimeInterval(90 * 86_400)
    }
  }

  private static func formatAxisLabel(
    start: Date,
    granularity: UsageAnalyticsChartGranularity,
    range: UsageAnalyticsRange,
    spansMultipleYears: Bool,
    calendar: Calendar
  ) -> String {
    switch granularity {
    case .hourly:
      return start.formatted(.dateTime.hour(.defaultDigits(amPM: .abbreviated)))
    case .daily:
      if range == .sevenDays {
        return start.formatted(.dateTime.weekday(.abbreviated))
      }
      return start.formatted(.dateTime.month(.abbreviated).day())
    case .weekly:
      return start.formatted(.dateTime.month(.abbreviated).day())
    case .monthly:
      if spansMultipleYears {
        return start.formatted(.dateTime.month(.abbreviated).year(.twoDigits))
      }
      return start.formatted(.dateTime.month(.abbreviated))
    case .quarterly:
      let quarter = ((calendar.component(.month, from: start) - 1) / 3) + 1
      let yearSuffix = calendar.component(.year, from: start) % 100
      return String(format: "Q%d '%02d", quarter, yearSuffix)
    }
  }

  private static func formatDetailLabel(
    start: Date,
    end: Date,
    granularity: UsageAnalyticsChartGranularity,
    spansMultipleYears: Bool,
    calendar: Calendar
  ) -> String {
    switch granularity {
    case .hourly:
      let startHour = start.formatted(.dateTime.hour(.defaultDigits(amPM: .abbreviated)))
      let endHour = end.formatted(.dateTime.hour(.defaultDigits(amPM: .abbreviated)))
      return "\(startHour)–\(endHour)"
    case .daily:
      if spansMultipleYears {
        return start.formatted(.dateTime.month(.abbreviated).day().year())
      }
      return start.formatted(.dateTime.weekday(.abbreviated).month(.abbreviated).day())
    case .weekly:
      let inclusiveEnd = calendar.date(byAdding: .day, value: -1, to: end) ?? end
      let startText = start.formatted(.dateTime.month(.abbreviated).day())
      let endText = inclusiveEnd.formatted(.dateTime.month(.abbreviated).day())
      return "\(startText)–\(endText)"
    case .monthly:
      return start.formatted(.dateTime.month(.wide).year())
    case .quarterly:
      let quarter = ((calendar.component(.month, from: start) - 1) / 3) + 1
      let year = calendar.component(.year, from: start)
      return "Q\(quarter) \(year)"
    }
  }
}
