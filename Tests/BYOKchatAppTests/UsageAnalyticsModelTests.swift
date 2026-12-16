import BYOKchatProviderCore
import Foundation
import Testing

@testable import BYOKchat

@MainActor
@Suite("iOS usage analytics model and budget")
struct UsageAnalyticsModelTests {
  @Test("UsageBudgetEvaluator clamps progress and evaluates warning thresholds")
  func budgetEvaluatorThresholds() {
    #expect(UsageBudgetEvaluator.progress(spent: Decimal(10), monthlyBudgetUSD: 0) == 0)
    #expect(
      UsageBudgetEvaluator.warningReached(
        spent: Decimal(10),
        monthlyBudgetUSD: 0,
        warningFraction: 0.8
      ) == false
    )

    #expect(UsageBudgetEvaluator.progress(spent: Decimal(25), monthlyBudgetUSD: 100) == 0.25)
    #expect(UsageBudgetEvaluator.progress(spent: Decimal(150), monthlyBudgetUSD: 100) == 1.0)
    #expect(
      UsageBudgetEvaluator.warningReached(
        spent: Decimal(79),
        monthlyBudgetUSD: 100,
        warningFraction: 0.8
      ) == false
    )
    #expect(
      UsageBudgetEvaluator.warningReached(
        spent: Decimal(80),
        monthlyBudgetUSD: 100,
        warningFraction: 0.8
      ) == true
    )
  }

  @Test("UsageAnalyticsModel clamps Free range, builds compact chart series, resolves display names, and loads per-chat details")
  func overviewAndConversationLifecycle() async throws {
    let context = try await makeIOSAnalyticsTestContext()
    defer { context.cleanup() }

    let now = Calendar.current
      .startOfDay(for: Date(timeIntervalSince1970: 1_800_000_000))
      .addingTimeInterval(14 * 60 * 60)

    let account = try await context.services.accountManager.createAccount(
      kind: .anthropic,
      label: "Anthropic Personal",
      credential: "sk-ant-ios-test",
      defaultModelID: "claude-sonnet-4-5"
    )
    try await context.services.providerWorkspace.mergeModels(
      [
        ProviderModel(
          providerID: account.providerID,
          id: "claude-sonnet-4-5",
          displayName: "Claude Sonnet 4.5",
          contextWindow: 200_000
        )
      ],
      for: account.id
    )

    let chat = try await context.services.conversationStore.createConversation(
      providerID: account.providerID,
      accountID: account.id,
      modelID: "claude-sonnet-4-5"
    )
    try await context.services.conversationStore.renameConversation(chat.id, title: "iOS Analytics Plan")
    let turn = try await context.services.conversationStore.beginTurn(
      conversationID: chat.id,
      userText: "Summarize spend",
      at: now.addingTimeInterval(-120)
    )
    let metadata = ChatBilling.metadata(
      existing: ["costUSD": "0.40"],
      usage: ProviderUsage(
        inputTokens: 50_000,
        outputTokens: 1_500,
        cachedInputTokens: 20_000,
        reasoningTokens: 500,
        cacheWriteTokens: 5_000
      ),
      model: nil,
      modelRequestCount: 1,
      toolCallCount: 2
    )
    _ = try await context.services.conversationStore.completeMessage(
      conversationID: chat.id,
      messageID: turn.assistantMessage.id,
      response: ProviderResponse(
        text: "All set.",
        providerID: account.providerID,
        accountID: account.id,
        modelID: "claude-sonnet-4-5",
        usage: ProviderUsage(
          inputTokens: 50_000,
          outputTokens: 1_500,
          cachedInputTokens: 20_000,
          reasoningTokens: 500,
          cacheWriteTokens: 5_000
        ),
        metadata: metadata
      ),
      at: now.addingTimeInterval(-60)
    )
    try await context.services.conversationStore.setContextOmissionCount(3, conversationID: chat.id)

    await context.services.telemetryRecorder.record(
      TelemetryEvent(
        timestamp: now.addingTimeInterval(-60),
        dataClass: .analytics,
        category: .provider,
        name: .providerRequestCompleted,
        outcome: .success,
        conversationID: chat.id,
        messageID: turn.assistantMessage.id,
        providerID: account.providerID,
        accountID: account.id,
        modelID: "claude-sonnet-4-5",
        durationMilliseconds: 1_200,
        timeToFirstTokenMilliseconds: 320,
        metadata: ["outputTokensPerSecond": "48.5"]
      )
    )

    let analyticsModel = UsageAnalyticsModel(services: context.services)

    // Free clamps 30D to Today.
    await analyticsModel.load(range: .thirtyDays, hasPro: false, reloadCorpus: true, reference: now)
    #expect(analyticsModel.hasLoaded == true)
    #expect(analyticsModel.loadedRange == .today)
    #expect(analyticsModel.overviewTimeSeries.granularity == .hourly)
    #expect(analyticsModel.overviewSnapshot.aggregate.costUSD == Decimal(string: "0.40"))
    #expect(analyticsModel.overviewModelDisplayName(for: "claude-sonnet-4-5") == "Claude Sonnet 4.5")
    #expect(analyticsModel.overviewProviderDisplayName(for: account.providerID.rawValue) == "Anthropic")

    // Pro loads 30D with compact iOS tick cap (<= 5).
    await analyticsModel.load(range: .thirtyDays, hasPro: true, reloadCorpus: false, reference: now)
    #expect(analyticsModel.loadedRange == .thirtyDays)
    #expect(analyticsModel.overviewTimeSeries.buckets.count == 30)
    #expect(analyticsModel.overviewTimeSeries.axisTickIndices.count <= UsageAnalyticsModel.defaultCompactMaxAxisTicks)

    // Per-conversation analytics resolves context window & omitted count.
    let savedConversation = try #require(analyticsModel.conversation(for: chat.id))
    await analyticsModel.loadConversation(savedConversation, reference: now)
    #expect(analyticsModel.hasLoadedConversation == true)
    #expect(analyticsModel.loadedConversationID == chat.id)
    #expect(analyticsModel.conversationSnapshot.aggregate.costUSD == Decimal(string: "0.40"))
    #expect(analyticsModel.conversationContextUsage?.usedInputTokens == 50_000)
    #expect(analyticsModel.conversationContextUsage?.contextWindow == 200_000)
    #expect(analyticsModel.conversationContextUsage?.omittedMessageCount == 3)
    #expect(analyticsModel.conversationModelDisplayName(for: "claude-sonnet-4-5") == "Claude Sonnet 4.5")

    // Clearing telemetry preserves saved chat spend/usage.
    await analyticsModel.clearTelemetry(range: .thirtyDays, hasPro: true, reference: now)
    #expect(analyticsModel.telemetryEvents.isEmpty)
    #expect(analyticsModel.overviewSnapshot.aggregate.costUSD == Decimal(string: "0.40"))
  }
}

@MainActor
private struct IOSAnalyticsTestContext {
  let parent: URL
  let suiteName: String
  let services: BYOKCoreServices

  func cleanup() {
    try? FileManager.default.removeItem(at: parent)
    UserDefaults(suiteName: suiteName)?.removePersistentDomain(forName: suiteName)
  }
}

@MainActor
private func makeIOSAnalyticsTestContext() async throws -> IOSAnalyticsTestContext {
  let parent = FileManager.default.temporaryDirectory
    .appendingPathComponent("byok-ios-analytics-tests-\(UUID().uuidString)", isDirectory: true)
  let root = parent.appendingPathComponent("Workspace", isDirectory: true)
  let telemetry = parent.appendingPathComponent("Telemetry", isDirectory: true)
  let suiteName = "byok-ios-analytics-tests-\(UUID().uuidString)"
  let storage = BYOKStorageEnvironment(
    rootDirectory: root,
    userDefaultsSuiteName: suiteName,
    credentialService: "tests.byok.ios.analytics.credentials.\(UUID().uuidString)",
    mcpCredentialService: "tests.byok.ios.analytics.mcp.\(UUID().uuidString)",
    telemetryDirectory: telemetry
  )

  try await BYOKStorageBootstrap.prepare(environment: storage)
  let services = try BYOKCoreServices(
    environment: storage,
    credentialVault: InMemoryCredentialVault(),
    mcpCredentialVault: InMemoryMCPCredentialVault()
  )
  try await services.loadStoredState()
  return IOSAnalyticsTestContext(parent: parent, suiteName: suiteName, services: services)
}

@Test func iOSAnalyticsErrorHelpersEmitValidTokens() {
  #expect(
    BYOKAppAnalytics.providerComponent(prefix: "chat", providerKind: .anthropic) == "chat_anthropic"
  )
  #expect(
    BYOKAppAnalytics.providerComponent(prefix: "provider", providerID: BuiltInProviders.geminiID)
      == "provider_gemini"
  )
  #expect(BYOKAppAnalytics.providerComponent(prefix: "chat", providerID: nil) == "chat_custom")

  let stages: [AppBootstrapStage] = [
    .preparingStorage,
    .loadingProviders,
    .loadingProjects,
    .loadingTools,
    .loadingChats,
    .reconciling,
    .preparingChat,
  ]
  for stage in stages {
    let op = stage.analyticsOperation
    #expect(!op.isEmpty)
    #expect(op.count <= BYOKAnalyticsErrorClassifier.maximumSlugLength)
    #expect(op.first?.isLowercase == true)
  }
}

@MainActor
@Test func iOSAnalyticsKillSwitchDisablesCollection() {
  #expect(BYOKProductAnalyticsPolicy.isDisabled)
  #expect(!BYOKAppAnalytics.isFeatureEnabled)
  #expect(!BYOKAppAnalytics.isEnabled)
  #expect(BYOKAppAnalytics.activeClient == nil)
}
