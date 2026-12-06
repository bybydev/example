import BYOKchatProviderCore
import Foundation
import Observation

nonisolated enum UsageBudgetEvaluator {
  static func progress(spent: Decimal, monthlyBudgetUSD: Double) -> Double {
    guard monthlyBudgetUSD > 0 else { return 0 }
    let value = NSDecimalNumber(decimal: spent).doubleValue
    return min(max(value / monthlyBudgetUSD, 0), 1)
  }

  static func warningReached(
    spent: Decimal,
    monthlyBudgetUSD: Double,
    warningFraction: Double
  ) -> Bool {
    guard monthlyBudgetUSD > 0 else { return false }
    let value = NSDecimalNumber(decimal: spent).doubleValue
    return value >= monthlyBudgetUSD * warningFraction
  }
}

private struct UsageAnalyticsOverviewComputation: Sendable {
  let snapshot: UsageAnalyticsSnapshot
  let budgetSnapshot: UsageAnalyticsSnapshot
  let timeSeries: UsageAnalyticsTimeSeries
  let conversationsByID: [ConversationID: ChatConversation]
  let modelNameIndex: [String: String]
  let providerDisplayNamesByID: [String: String]
  let modelDisplayNamesByID: [String: String]
}

private struct UsageAnalyticsConversationComputation: Sendable {
  let snapshot: ConversationUsageAnalyticsSnapshot
  let contextUsage: ConversationContextUsage?
  let providerDisplayNamesByID: [String: String]
  let modelDisplayNamesByID: [String: String]
}

@MainActor
@Observable
final class UsageAnalyticsModel {
  static let defaultCompactMaxAxisTicks = 5

  private(set) var conversations: [ChatConversation] = []
  private(set) var conversationsByID: [ConversationID: ChatConversation] = [:]
  private(set) var accounts: [ProviderAccount] = []
  private(set) var modelsByAccount: [ProviderAccountID: [AccountModelRecord]] = [:]

  private(set) var telemetryEvents: [TelemetryEvent] = []
  private(set) var dailyRollups: [TelemetryDailyRollup] = []
  private(set) var dailyErrorRollups: [TelemetryDailyErrorRollup] = []
  private(set) var statistics = TelemetryStoreStatistics.empty
  private(set) var overviewSnapshot = UsageAnalyticsSnapshot(
    aggregate: ChatUsageAggregate(),
    performance: TelemetryPerformanceAggregate(),
    failureBreakdown: [],
    providerBreakdown: [],
    modelBreakdown: []
  )
  private(set) var budgetSnapshot = UsageAnalyticsSnapshot(
    aggregate: ChatUsageAggregate(),
    performance: TelemetryPerformanceAggregate(),
    failureBreakdown: [],
    providerBreakdown: [],
    modelBreakdown: []
  )
  private(set) var overviewTimeSeries: UsageAnalyticsTimeSeries = .empty
  private(set) var providerDisplayNamesByID: [String: String] = [:]
  private(set) var modelDisplayNamesByID: [String: String] = [:]
  private(set) var overviewTelemetryUnavailable = false
  private(set) var isLoading = false
  private(set) var hasLoaded = false
  private(set) var isClearingTelemetry = false
  private(set) var loadedRange: UsageAnalyticsRange = .today

  private(set) var conversationSnapshot = ConversationUsageAnalyticsSnapshot(
    aggregate: ChatUsageAggregate(),
    performance: TelemetryPerformanceAggregate()
  )
  private(set) var conversationContextUsage: ConversationContextUsage?
  private(set) var conversationProviderDisplayNamesByID: [String: String] = [:]
  private(set) var conversationModelDisplayNamesByID: [String: String] = [:]
  private(set) var conversationTelemetryUnavailable = false
  private(set) var isLoadingConversation = false
  private(set) var hasLoadedConversation = false
  private(set) var loadedConversationID: ConversationID?

  @ObservationIgnored private var overviewLoadGeneration = 0
  @ObservationIgnored private var conversationLoadGeneration = 0
  @ObservationIgnored private var cachedBudgetRange: UsageAnalyticsRange?
  @ObservationIgnored private var cachedModelNameIndex: [String: String] = [:]

  private let conversationStore: ConversationStore
  private let providerWorkspace: ProviderWorkspaceStore
  private let telemetryRecorder: TelemetryRecorder

  init(
    conversationStore: ConversationStore,
    providerWorkspace: ProviderWorkspaceStore,
    telemetryRecorder: TelemetryRecorder
  ) {
    self.conversationStore = conversationStore
    self.providerWorkspace = providerWorkspace
    self.telemetryRecorder = telemetryRecorder
  }

  convenience init(services: BYOKCoreServices) {
    self.init(
      conversationStore: services.conversationStore,
      providerWorkspace: services.providerWorkspace,
      telemetryRecorder: services.telemetryRecorder
    )
  }

  func load(
    range: UsageAnalyticsRange = .today,
    hasPro: Bool = true,
    retry: Bool = false,
    reloadCorpus: Bool = true,
    reference: Date = .now,
    maxAxisTicks: Int = UsageAnalyticsModel.defaultCompactMaxAxisTicks
  ) async {
    overviewLoadGeneration &+= 1
    let generation = overviewLoadGeneration
    let effectiveRange = range.accessible(hasPro: hasPro)
    let budgetRange = UsageAnalyticsRange.month.accessible(hasPro: hasPro)
    let shouldReloadCorpus = reloadCorpus || !hasLoaded

    isLoading = true
    defer {
      if generation == overviewLoadGeneration {
        isLoading = false
      }
    }

    let conversationStore = self.conversationStore
    let providerWorkspace = self.providerWorkspace
    let telemetryRecorder = self.telemetryRecorder

    if retry {
      await telemetryRecorder.retryAfterFailure()
    }

    let loadedConversations: [ChatConversation]
    let loadedAccounts: [ProviderAccount]
    let loadedModelsByAccount: [ProviderAccountID: [AccountModelRecord]]
    let analyticsLoadResult: TelemetryAnalyticsRangeLoadResult

    if shouldReloadCorpus {
      async let conversationsTask = conversationStore.analyticsConversations()
      async let workspaceSnapshotTask = providerWorkspace.snapshot()
      async let analyticsLoadTask = telemetryRecorder.loadAnalytics(
        range: effectiveRange,
        reference: reference,
        limit: TelemetryStoreConfiguration.maximumRecentEventQueryCount
      )

      let rawConversations = await conversationsTask
      let workspaceSnapshot = await workspaceSnapshotTask
      analyticsLoadResult = await analyticsLoadTask

      guard !Task.isCancelled, generation == overviewLoadGeneration else { return }

      loadedConversations = rawConversations
      loadedAccounts = workspaceSnapshot.accounts
      loadedModelsByAccount = Dictionary(grouping: workspaceSnapshot.modelRecords, by: \.accountID)
    } else {
      analyticsLoadResult = await telemetryRecorder.loadAnalytics(
        range: effectiveRange,
        reference: reference,
        limit: TelemetryStoreConfiguration.maximumRecentEventQueryCount
      )

      guard !Task.isCancelled, generation == overviewLoadGeneration else { return }

      loadedConversations = conversations
      loadedAccounts = accounts
      loadedModelsByAccount = modelsByAccount
    }

    let loadedEvents: [TelemetryEvent]
    let loadedRollups: [TelemetryDailyRollup]
    let loadedErrorRollups: [TelemetryDailyErrorRollup]
    let loadedStatistics: TelemetryStoreStatistics
    let unavailable: Bool

    switch analyticsLoadResult {
    case .loaded(let events, let rollups, let errorRollups, let stats):
      loadedEvents = events
      loadedRollups = rollups
      loadedErrorRollups = errorRollups
      loadedStatistics = stats
      unavailable = false
    case .unavailable:
      loadedEvents = []
      loadedRollups = []
      loadedErrorRollups = []
      loadedStatistics = .empty
      unavailable = true
    }

    let existingBudgetRange = shouldReloadCorpus ? nil : cachedBudgetRange
    let existingBudgetSnapshot = budgetSnapshot
    let existingModelNameIndex = shouldReloadCorpus ? nil : cachedModelNameIndex
    let existingConversationsByID = shouldReloadCorpus ? nil : conversationsByID

    let computed = await Task.detached(priority: .userInitiated) {
      let snapshot = UsageAnalytics.snapshot(
        conversations: loadedConversations,
        telemetryEvents: loadedEvents,
        dailyRollups: loadedRollups,
        dailyErrorRollups: loadedErrorRollups,
        range: effectiveRange,
        reference: reference
      )
      let timeSeries = UsageAnalyticsTimeSeriesBuilder.build(
        conversations: loadedConversations,
        range: effectiveRange,
        reference: reference,
        maxAxisTicks: maxAxisTicks
      )
      let budget: UsageAnalyticsSnapshot
      if budgetRange == effectiveRange {
        budget = snapshot
      } else if existingBudgetRange == budgetRange {
        budget = existingBudgetSnapshot
      } else {
        budget = UsageAnalytics.snapshot(
          conversations: loadedConversations,
          telemetryEvents: [],
          range: budgetRange,
          reference: reference
        )
      }
      let byID = existingConversationsByID ?? Dictionary(
        loadedConversations.map { ($0.id, $0) },
        uniquingKeysWith: { first, _ in first }
      )
      let modelIndex = existingModelNameIndex
        ?? UsageAnalyticsFormatting.buildModelDisplayNameIndex(modelsByAccount: loadedModelsByAccount)

      var providerNames: [String: String] = [:]
      providerNames.reserveCapacity(snapshot.providerBreakdown.count)
      for row in snapshot.providerBreakdown {
        providerNames[row.id] = UsageAnalyticsFormatting.providerDisplayName(
          row.id,
          accounts: loadedAccounts
        )
      }

      var modelNames: [String: String] = [:]
      modelNames.reserveCapacity(snapshot.modelBreakdown.count)
      for row in snapshot.modelBreakdown {
        let trimmed = row.id.trimmingCharacters(in: .whitespacesAndNewlines)
        modelNames[row.id] = modelIndex[trimmed] ?? row.id
      }

      return UsageAnalyticsOverviewComputation(
        snapshot: snapshot,
        budgetSnapshot: budget,
        timeSeries: timeSeries,
        conversationsByID: byID,
        modelNameIndex: modelIndex,
        providerDisplayNamesByID: providerNames,
        modelDisplayNamesByID: modelNames
      )
    }.value

    guard !Task.isCancelled, generation == overviewLoadGeneration else { return }

    if shouldReloadCorpus {
      conversations = loadedConversations
      conversationsByID = computed.conversationsByID
      accounts = loadedAccounts
      modelsByAccount = loadedModelsByAccount
      cachedModelNameIndex = computed.modelNameIndex
    }
    telemetryEvents = loadedEvents
    dailyRollups = loadedRollups
    dailyErrorRollups = loadedErrorRollups
    statistics = loadedStatistics
    overviewTelemetryUnavailable = unavailable
    overviewSnapshot = computed.snapshot
    budgetSnapshot = computed.budgetSnapshot
    overviewTimeSeries = computed.timeSeries
    cachedBudgetRange = budgetRange
    providerDisplayNamesByID = computed.providerDisplayNamesByID
    modelDisplayNamesByID = computed.modelDisplayNamesByID
    loadedRange = effectiveRange
    hasLoaded = true
  }

  func loadConversation(
    _ conversation: ChatConversation,
    accounts overrideAccounts: [ProviderAccount]? = nil,
    modelsByAccount overrideModelsByAccount: [ProviderAccountID: [AccountModelRecord]]? = nil,
    range: UsageAnalyticsRange = .all,
    retry: Bool = false,
    reference: Date = .now
  ) async {
    conversationLoadGeneration &+= 1
    let generation = conversationLoadGeneration

    if loadedConversationID != conversation.id {
      hasLoadedConversation = false
    }
    isLoadingConversation = true
    defer {
      if generation == conversationLoadGeneration {
        isLoadingConversation = false
      }
    }

    let providerWorkspace = self.providerWorkspace
    let telemetryRecorder = self.telemetryRecorder

    if retry {
      await telemetryRecorder.retryAfterFailure()
    }

    let resolvedAccounts: [ProviderAccount]
    let resolvedModelsByAccount: [ProviderAccountID: [AccountModelRecord]]
    let scopedResult: TelemetryScopedLoadResult

    if let overrideAccounts, let overrideModelsByAccount {
      resolvedAccounts = overrideAccounts
      resolvedModelsByAccount = overrideModelsByAccount
      scopedResult = await telemetryRecorder.loadConversationAnalytics(
        conversationID: conversation.id,
        limit: TelemetryStoreConfiguration.maximumRecentEventQueryCount
      )
    } else if hasLoaded {
      resolvedAccounts = accounts
      resolvedModelsByAccount = modelsByAccount
      scopedResult = await telemetryRecorder.loadConversationAnalytics(
        conversationID: conversation.id,
        limit: TelemetryStoreConfiguration.maximumRecentEventQueryCount
      )
    } else {
      async let workspaceSnapshotTask = providerWorkspace.snapshot()
      async let scopedTask = telemetryRecorder.loadConversationAnalytics(
        conversationID: conversation.id,
        limit: TelemetryStoreConfiguration.maximumRecentEventQueryCount
      )
      let workspaceSnapshot = await workspaceSnapshotTask
      scopedResult = await scopedTask
      resolvedAccounts = workspaceSnapshot.accounts
      resolvedModelsByAccount = Dictionary(grouping: workspaceSnapshot.modelRecords, by: \.accountID)
    }

    guard !Task.isCancelled, generation == conversationLoadGeneration else { return }

    let scopedEvents: [TelemetryEvent]
    let unavailable: Bool
    switch scopedResult {
    case .loaded(let events):
      scopedEvents = events
      unavailable = false
    case .unavailable:
      scopedEvents = []
      unavailable = true
    }

    let existingIndex = cachedModelNameIndex
    let computed = await Task.detached(priority: .userInitiated) {
      let snapshot = UsageAnalytics.conversationSnapshot(
        conversation: conversation,
        telemetryEvents: scopedEvents,
        range: range,
        reference: reference
      )
      let contextUsage = UsageAnalyticsFormatting.conversationContextUsage(
        conversation: conversation,
        telemetryEvents: scopedEvents,
        accounts: resolvedAccounts,
        modelsByAccount: resolvedModelsByAccount
      )
      let modelIndex = existingIndex.isEmpty
        ? UsageAnalyticsFormatting.buildModelDisplayNameIndex(modelsByAccount: resolvedModelsByAccount)
        : existingIndex

      var providerNames: [String: String] = [:]
      providerNames.reserveCapacity(snapshot.providerBreakdown.count)
      for row in snapshot.providerBreakdown {
        providerNames[row.id] = UsageAnalyticsFormatting.providerDisplayName(
          row.id,
          accounts: resolvedAccounts
        )
      }

      var modelNames: [String: String] = [:]
      modelNames.reserveCapacity(snapshot.modelBreakdown.count)
      for row in snapshot.modelBreakdown {
        let trimmed = row.id.trimmingCharacters(in: .whitespacesAndNewlines)
        modelNames[row.id] = modelIndex[trimmed]
          ?? UsageAnalyticsFormatting.modelDisplayName(
            row.id,
            modelsByAccount: resolvedModelsByAccount
          )
      }

      return UsageAnalyticsConversationComputation(
        snapshot: snapshot,
        contextUsage: contextUsage,
        providerDisplayNamesByID: providerNames,
        modelDisplayNamesByID: modelNames
      )
    }.value

    guard !Task.isCancelled, generation == conversationLoadGeneration else { return }

    conversationTelemetryUnavailable = unavailable
    conversationSnapshot = computed.snapshot
    conversationContextUsage = computed.contextUsage
    conversationProviderDisplayNamesByID = computed.providerDisplayNamesByID
    conversationModelDisplayNamesByID = computed.modelDisplayNamesByID
    loadedConversationID = conversation.id
    hasLoadedConversation = true
  }

  func clearTelemetry(
    range: UsageAnalyticsRange,
    hasPro: Bool,
    reference: Date = .now
  ) async {
    guard !isClearingTelemetry else { return }
    isClearingTelemetry = true
    defer { isClearingTelemetry = false }
    await telemetryRecorder.clearAllTelemetry()
    await load(
      range: range,
      hasPro: hasPro,
      retry: true,
      reloadCorpus: true,
      reference: reference
    )
  }

  func conversation(for id: ConversationID) -> ChatConversation? {
    conversationsByID[id]
  }

  func overviewProviderDisplayName(for id: String) -> String {
    providerDisplayNamesByID[id] ?? UsageAnalyticsFormatting.providerDisplayName(id, accounts: accounts)
  }

  func overviewModelDisplayName(for id: String) -> String {
    modelDisplayNamesByID[id] ?? id
  }

  func conversationProviderDisplayName(for id: String) -> String {
    conversationProviderDisplayNamesByID[id]
      ?? UsageAnalyticsFormatting.providerDisplayName(id, accounts: accounts)
  }

  func conversationModelDisplayName(for id: String) -> String {
    conversationModelDisplayNamesByID[id] ?? id
  }
}
