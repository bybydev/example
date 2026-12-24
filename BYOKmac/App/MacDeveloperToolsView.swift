#if DEBUG
import AppKit
import BYOKchatProviderCore
import Foundation
import MacAppFoundation
import SwiftUI

@MainActor
enum MacDeveloperTools {
  static func configuration(
    model: MacAppModel,
    purchases: PurchaseManager,
    replayOnboarding: @escaping @MainActor () -> Void
  ) -> FoundationDeveloperConfiguration {
    var replays = MacPurchaseStore.developerConfiguration.replays
    for feature in MacProFeature.allCases {
      replays.append(
        FoundationDeveloperReplay(
          id: "upsell-\(feature.rawValue)",
          title: "Upsell · \(feature.title)",
          systemImage: featureSymbol(feature)
        ) { _ in
          MacProUpsellSheet(feature: feature)
        }
      )
    }

    let sections: [FoundationDeveloperSection] = [
      FoundationDeveloperSection(
        id: "byok-chat-tools",
        title: "BYOK Chat",
        items: [
          .destination(
            FoundationDeveloperDestination(
              id: "model-catalog",
              title: "Model Catalog",
              systemImage: "square.stack.3d.up"
            ) {
              MacCatalogInspectorTab(model: model)
                .padding(16)
                .background(MacDesignTokens.Colors.canvas)
            }
          ),
          .destination(
            FoundationDeveloperDestination(
              id: "fts5-search",
              title: "FTS5 Search",
              systemImage: "magnifyingglass"
            ) {
              MacFTS5InspectorTab(model: model, purchases: purchases)
                .padding(16)
                .background(MacDesignTokens.Colors.canvas)
            }
          ),
          .destination(
            FoundationDeveloperDestination(
              id: "seed-data",
              title: "Seed Data",
              systemImage: "tray.and.arrow.down.fill"
            ) {
              MacSeedDataTab(model: model)
                .padding(16)
                .background(MacDesignTokens.Colors.canvas)
            }
          ),
          .destination(
            FoundationDeveloperDestination(
              id: "native-renderer",
              title: "Native Chat Renderer",
              systemImage: "bolt.horizontal.fill"
            ) {
              MacNativeRendererDevTab(model: model)
                .padding(16)
                .background(MacDesignTokens.Colors.canvas)
            }
          ),
          .destination(
            FoundationDeveloperDestination(
              id: "provider-console",
              title: "Provider Console",
              systemImage: "terminal"
            ) {
              MacProviderConsoleTab(model: model)
                .padding(16)
                .background(MacDesignTokens.Colors.canvas)
            }
          ),
          .action(
            FoundationDeveloperAction(
              id: "replay-onboarding",
              title: "Replay Onboarding",
              systemImage: "rectangle.stack.fill"
            ) {
              await MainActor.run {
                replayOnboarding()
              }
            }
          ),
        ]
      )
    ]

    return FoundationDeveloperConfiguration(
      replays: replays,
      additionalSections: sections
    )
  }

  private static func featureSymbol(_ feature: MacProFeature) -> String {
    switch feature {
    case .providerAccounts: "key.horizontal.fill"
    case .projects: "folder.fill"
    case .mcpServers: "shippingbox.fill"
    case .analytics: "chart.bar.xaxis"
    case .themes: "paintpalette.fill"
    case .chatSearch: "magnifyingglass"
    }
  }
}

// MARK: - Model Catalog Inspector

@MainActor
private struct MacCatalogInspectorTab: View {
  let model: MacAppModel

  @State private var searchText = ""
  @State private var isWorking = false
  @State private var actionStatus: String?
  @State private var actionError: String?
  @State private var cachedFileBytes: Int64?

  private var providers: MacProviderModel? { model.providers }
  private var status: ModelCatalogStatus? { providers?.modelCatalogStatus }

  private var activeSnapshot: ModelCatalogSnapshot? {
    _ = providers?.modelCatalogRevision
    return ModelCatalogRegistry.current
  }

  private var bundledSnapshot: ModelCatalogSnapshot? {
    ModelCatalogRegistry.bundled
  }

  private struct ProviderSectionSummary: Identifiable {
    var id: String { key }
    let key: String
    let models: [ModelCatalog.ModelEntry]
    let ruleCount: Int
    let pricingByModelID: [String: ModelPricingCatalog.Entry]
  }

  private var filteredSections: [ProviderSectionSummary] {
    guard let catalog = activeSnapshot?.catalog else { return [] }
    var pricingByProvider: [String: [String: ModelPricingCatalog.Entry]] = [:]
    for entry in catalog.pricing.entries {
      for modelID in entry.modelIDs {
        pricingByProvider[entry.provider, default: [:]][modelID] = entry
      }
    }

    let query = searchText.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
    return catalog.providers
      .keys
      .sorted()
      .compactMap { key -> ProviderSectionSummary? in
        guard let section = catalog.providers[key] else { return nil }
        let matchedModels: [ModelCatalog.ModelEntry]
        if query.isEmpty || key.lowercased().contains(query) {
          matchedModels = section.models
        } else {
          matchedModels = section.models.filter { entry in
            entry.id.lowercased().contains(query)
              || entry.displayName.lowercased().contains(query)
          }
          if matchedModels.isEmpty { return nil }
        }
        return ProviderSectionSummary(
          key: key,
          models: matchedModels,
          ruleCount: section.reasoningRules.count,
          pricingByModelID: pricingByProvider[key] ?? [:]
        )
      }
  }

  var body: some View {
    ScrollView {
      VStack(alignment: .leading, spacing: 16) {
        HStack(alignment: .top, spacing: 16) {
          GroupBox("Active Catalog") {
            VStack(alignment: .leading, spacing: 8) {
              if let status {
                LabeledContent(
                  "Active Layer",
                  value: status.source == .remote ? "Layer 2 (Remote)" : "Layer 1 (Bundled)"
                )
                LabeledContent("Version", value: status.version)
                LabeledContent("Revision", value: status.revision.formatted())
                LabeledContent("Schema", value: "v\(status.schemaVersion)")
                if let generatedAt = status.generatedAt {
                  LabeledContent("Generated", value: generatedAt)
                }
                LabeledContent(
                  "Entries",
                  value: "\(status.providerCount) providers · \(status.modelCount) models · \(status.pricingEntryCount) prices"
                )
                LabeledContent("Reasoning Rules", value: status.reasoningRuleCount.formatted())
              } else {
                Text("Catalog status unavailable until workspace startup finishes.")
                  .foregroundStyle(MacDesignTokens.Colors.textMuted)
              }
            }
            .padding(8)
            .frame(maxWidth: .infinity, alignment: .leading)
          }

          GroupBox("Layer 1 (Bundled) vs Layer 2 (Remote)") {
            VStack(alignment: .leading, spacing: 8) {
              if let bundled = bundledSnapshot {
                let bundledModels = bundled.catalog.providers.values.reduce(0) { $0 + $1.models.count }
                LabeledContent("Layer 1 Bundled", value: "\(bundled.version) (rev \(bundled.revision)) · \(bundledModels) models")
              } else {
                LabeledContent("Layer 1 Bundled", value: "Missing")
              }

              if let status {
                LabeledContent("Remote URL") {
                  Text(status.remoteURL.absoluteString)
                    .font(.caption.monospaced())
                    .textSelection(.enabled)
                    .lineLimit(1)
                    .truncationMode(.middle)
                }
                LabeledContent(
                  "Cached Remote",
                  value: status.cachedVersion.map { version in
                    status.cachedRevision.map { "\(version) (rev \($0))" } ?? version
                  } ?? "None"
                )
                if let cachedFileBytes {
                  LabeledContent(
                    "Disk Cache",
                    value: ByteCountFormatter.string(fromByteCount: cachedFileBytes, countStyle: .file)
                  )
                }
                if let etag = status.etag {
                  LabeledContent("ETag") {
                    Text(etag)
                      .font(.caption.monospaced())
                      .lineLimit(1)
                      .truncationMode(.middle)
                      .textSelection(.enabled)
                  }
                }
                if let lastCheckedAt = status.lastCheckedAt {
                  LabeledContent(
                    "Last Checked",
                    value: lastCheckedAt.formatted(date: .abbreviated, time: .standard)
                  )
                }
                if let lastUpdatedAt = status.lastUpdatedAt {
                  LabeledContent(
                    "Last Updated",
                    value: lastUpdatedAt.formatted(date: .abbreviated, time: .standard)
                  )
                }
                if let lastFailureAt = status.lastFailureAt {
                  LabeledContent(
                    "Last Failure",
                    value: lastFailureAt.formatted(date: .abbreviated, time: .standard)
                  )
                }
                if let lastFailureMessage = status.lastFailureMessage {
                  Text(lastFailureMessage)
                    .font(.caption)
                    .foregroundStyle(.red)
                }
              }
            }
            .padding(8)
            .frame(maxWidth: .infinity, alignment: .leading)
          }
        }

        GroupBox("Catalog Actions") {
          VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 10) {
              Button("Force Refresh Catalog", systemImage: "arrow.clockwise") {
                Task { await refreshCatalog(force: true) }
              }
              .buttonStyle(MacActionButtonStyle(.secondary))
              .disabled(isWorking || providers == nil || providers?.isRefreshingModelCatalog == true)

              Button("Check If Stale (TTL)", systemImage: "clock.arrow.circlepath") {
                Task { await refreshCatalog(force: false) }
              }
              .buttonStyle(MacActionButtonStyle(.secondary))
              .disabled(isWorking || providers == nil || providers?.isRefreshingModelCatalog == true)

              Button("Clear Catalog Cache", systemImage: "trash", role: .destructive) {
                Task { await clearCache() }
              }
              .buttonStyle(MacActionButtonStyle(.destructive))
              .disabled(
                isWorking || providers == nil || providers?.isRefreshingModelCatalog == true
                  || (status?.cachedRevision == nil && status?.etag == nil && cachedFileBytes == nil)
              )

              if isWorking || providers?.isRefreshingModelCatalog == true {
                ProgressView()
                  .controlSize(.small)
              }
              Spacer()
            }

            if let actionStatus {
              Text(actionStatus)
                .font(.caption)
                .foregroundStyle(MacDesignTokens.Colors.textMuted)
            }
            if let actionError {
              Text(actionError)
                .font(.caption)
                .foregroundStyle(.red)
            }
          }
          .padding(8)
        }

        GroupBox("Browse Active Catalog Models") {
          VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 8) {
              Image(systemName: "magnifyingglass")
                .foregroundStyle(.secondary)
              TextField("Search providers or model IDs…", text: $searchText)
                .textFieldStyle(.plain)
              if !searchText.isEmpty {
                Button {
                  searchText = ""
                } label: {
                  Image(systemName: "xmark.circle.fill")
                    .foregroundStyle(.tertiary)
                }
                .buttonStyle(.plain)
              }
            }
            .padding(.horizontal, 9)
            .frame(height: 30)
            .background(Color.primary.opacity(0.045), in: RoundedRectangle(cornerRadius: 7))

            if filteredSections.isEmpty {
              Text("No catalog entries match your filter.")
                .font(.caption)
                .foregroundStyle(MacDesignTokens.Colors.textMuted)
                .padding(.vertical, 8)
            } else {
              ForEach(filteredSections) { section in
                DisclosureGroup {
                  VStack(alignment: .leading, spacing: 6) {
                    ForEach(section.models, id: \.id) { entry in
                      VStack(alignment: .leading, spacing: 2) {
                        HStack {
                          Text(entry.displayName)
                            .font(.subheadline.weight(.medium))
                          Spacer()
                          Text(entry.id)
                            .font(.caption.monospaced())
                            .foregroundStyle(MacDesignTokens.Colors.textMuted)
                            .textSelection(.enabled)
                        }
                        Text(modelSummary(entry, pricing: section.pricingByModelID[entry.id]))
                          .font(.caption)
                          .foregroundStyle(MacDesignTokens.Colors.textMuted)
                      }
                      .padding(.vertical, 3)
                      Divider()
                    }
                  }
                  .padding(.top, 4)
                } label: {
                  HStack {
                    Text(section.key)
                      .font(.subheadline.weight(.semibold))
                    Spacer()
                    Text("\(section.models.count) models · \(section.ruleCount) reasoning rules")
                      .font(.caption)
                      .foregroundStyle(MacDesignTokens.Colors.textMuted)
                  }
                }
              }
            }
          }
          .padding(8)
        }
      }
      .padding(4)
    }
    .onAppear {
      refreshDiskCacheSize()
    }
    .onChange(of: providers?.modelCatalogRevision) { _, _ in
      refreshDiskCacheSize()
    }
  }

  private func modelSummary(
    _ entry: ModelCatalog.ModelEntry,
    pricing: ModelPricingCatalog.Entry?
  ) -> String {
    var parts: [String] = []
    if let ctx = entry.contextWindow {
      parts.append("\(ctx.formatted()) ctx")
    }
    if let maxOut = entry.maxOutputTokens {
      parts.append("\(maxOut.formatted()) out")
    }
    if !entry.inputModalities.isEmpty {
      parts.append(entry.inputModalities.joined(separator: ", "))
    }
    if let pricing {
      let input = pricing.rates.input ?? "?"
      let output = pricing.rates.output ?? "?"
      parts.append("$\(input)/$\(output) per 1M")
    }
    return parts.isEmpty ? "No additional metadata" : parts.joined(separator: " · ")
  }

  private func refreshDiskCacheSize() {
    let url = model.storageEnvironment.layout.modelCatalogFile
    let values = try? url.resourceValues(forKeys: [.isRegularFileKey, .fileSizeKey])
    if values?.isRegularFile == true, let size = values?.fileSize {
      cachedFileBytes = Int64(size)
    } else {
      cachedFileBytes = nil
    }
  }

  private func refreshCatalog(force: Bool) async {
    guard let providers else { return }
    isWorking = true
    actionStatus = nil
    actionError = nil
    defer {
      isWorking = false
      refreshDiskCacheSize()
    }
    do {
      let result = try await providers.refreshModelCatalog(force: force)
      switch result {
      case .updated(let revision, let version):
        actionStatus = "Updated to Layer 2 remote catalog \(version) (rev \(revision))."
      case .notModified:
        actionStatus = "HTTP 304 Not Modified (ETag matched)."
      case .upToDate:
        actionStatus = "Skipped network check (within refresh interval)."
      case .throttled:
        actionStatus = "Skipped network check (recent failure retry cooldown)."
      case .ignoredOlderThanBundled(let remoteRevision, let bundledRevision):
        actionStatus = "Remote rev \(remoteRevision) is not newer than bundled rev \(bundledRevision); kept Layer 1."
      }
    } catch {
      actionError = error.localizedDescription
    }
  }

  private func clearCache() async {
    guard let providers else { return }
    isWorking = true
    actionStatus = nil
    actionError = nil
    defer {
      isWorking = false
      refreshDiskCacheSize()
    }
    do {
      try await providers.clearModelCatalogCache()
      actionStatus = "Cleared cached Layer 2 catalog and reverted to Layer 1 bundled."
    } catch {
      actionError = error.localizedDescription
    }
  }
}

// MARK: - FTS5 Search Inspector

@MainActor
private struct MacFTS5InspectorTab: View {
  let model: MacAppModel
  let purchases: PurchaseManager

  @State private var status: ConversationSearchIndexStatus?
  @State private var isWorking = false
  @State private var actionStatus: String?
  @State private var actionError: String?
  @State private var confirmClear = false
  @State private var testQuery = ""
  @State private var isRunningQuery = false
  @State private var testResult: ConversationSearchQueryResult?

  var body: some View {
    ScrollView {
      VStack(alignment: .leading, spacing: 16) {
        HStack(alignment: .top, spacing: 16) {
          GroupBox("Index Status & Coverage") {
            VStack(alignment: .leading, spacing: 8) {
              LabeledContent("Entitlement", value: purchases.hasPro ? "Pro (Full-text search)" : "Free (Titles only)")
              if let status {
                LabeledContent("Indexing Enabled", value: status.isEnabled ? "Yes" : "No")
                LabeledContent("Phase", value: phaseLabel(for: status))
                LabeledContent("Store Attached", value: status.isConfigured ? "SQLite FTS5" : "Not configured")
                LabeledContent("Total / Eligible Chats", value: "\(status.totalConversationCount) / \(status.eligibleConversationCount)")
                LabeledContent("Indexed / Stale Chats", value: "\(status.statistics.indexedConversationCount) / \(status.staleConversationCount)")
                LabeledContent("Indexed Docs / Messages", value: "\(status.statistics.indexedDocumentCount) / \(status.statistics.indexedMessageCount)")
                if status.excludedEmptyChatCount > 0 {
                  LabeledContent("Excluded Empty Drafts", value: status.excludedEmptyChatCount.formatted())
                }
                if status.quarantinedShardCount > 0 {
                  LabeledContent("Quarantined Shards", value: status.quarantinedShardCount.formatted())
                }
                if let lastError = status.statistics.lastErrorDescription {
                  Text(lastError)
                    .font(.caption)
                    .foregroundStyle(.red)
                }
              } else {
                Text("Status unavailable.")
                  .foregroundStyle(MacDesignTokens.Colors.textMuted)
              }
            }
            .padding(8)
            .frame(maxWidth: .infinity, alignment: .leading)
          }

          GroupBox("Database & Performance") {
            VStack(alignment: .leading, spacing: 8) {
              if let stats = status?.statistics {
                LabeledContent("Database File", value: stats.databaseExists ? "Present" : "Not created")
                LabeledContent("Schema Version", value: "v\(stats.schemaVersion)")
                LabeledContent("Tokenizer", value: stats.tokenizer)
                LabeledContent("Total Footprint", value: formattedBytes(stats.totalBytes))
                LabeledContent("Main / WAL / SHM", value: "\(formattedBytes(stats.databaseBytes)) / \(formattedBytes(stats.walBytes)) / \(formattedBytes(stats.shmBytes))")
                LabeledContent(
                  "Last Rebuild",
                  value: stats.lastRebuildAt?.formatted(date: .abbreviated, time: .standard) ?? "Never"
                )
                if let duration = stats.lastRebuildDurationMilliseconds {
                  LabeledContent("Rebuild Duration", value: formattedMilliseconds(duration))
                }
                LabeledContent(
                  "Last Sync",
                  value: stats.lastIncrementalSyncAt?.formatted(date: .abbreviated, time: .standard) ?? "Never"
                )
                if let latency = stats.lastQueryLatencyMilliseconds {
                  let hits = stats.lastQueryHitCount.map { " · \($0) hit\($0 == 1 ? "" : "s")" } ?? ""
                  LabeledContent("Last Query", value: "\(formattedMilliseconds(latency))\(hits)")
                }
                if !stats.databasePath.isEmpty {
                  Text(stats.databasePath)
                    .font(.caption2.monospaced())
                    .foregroundStyle(MacDesignTokens.Colors.textMuted)
                    .textSelection(.enabled)
                }
              } else {
                Text("Unavailable.")
                  .foregroundStyle(MacDesignTokens.Colors.textMuted)
              }
            }
            .padding(8)
            .frame(maxWidth: .infinity, alignment: .leading)
          }
        }

        GroupBox("Index Maintenance") {
          VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 10) {
              Button("Reconcile Index", systemImage: "arrow.triangle.2.circlepath") {
                Task { await reconcileIndex() }
              }
              .buttonStyle(MacActionButtonStyle(.secondary))
              .disabled(isWorking || model.coreServices == nil)

              Button("Rebuild Index", systemImage: "arrow.clockwise") {
                Task { await rebuildIndex() }
              }
              .buttonStyle(MacActionButtonStyle(.secondary))
              .disabled(isWorking || model.coreServices == nil)

              Button("Clear Index", systemImage: "trash", role: .destructive) {
                confirmClear = true
              }
              .buttonStyle(MacActionButtonStyle(.destructive))
              .disabled(isWorking || status?.statistics.databaseExists != true)

              Button("Refresh Status", systemImage: "arrow.clockwise.circle") {
                Task { await reloadStatus() }
              }
              .buttonStyle(MacActionButtonStyle(.secondary))
              .disabled(isWorking)

              if isWorking {
                ProgressView()
                  .controlSize(.small)
              }
              Spacer()
            }

            if let actionStatus {
              Text(actionStatus)
                .font(.caption)
                .foregroundStyle(MacDesignTokens.Colors.textMuted)
            }
            if let actionError {
              Text(actionError)
                .font(.caption)
                .foregroundStyle(.red)
            }
          }
          .padding(8)
        }

        GroupBox("Live Test Query Runner") {
          VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 8) {
              TextField("Enter full-text search query…", text: $testQuery)
                .textFieldStyle(.roundedBorder)
                .onSubmit {
                  Task { await runTestQuery() }
                }

              Button("Run Query", systemImage: "play.fill") {
                Task { await runTestQuery() }
              }
              .buttonStyle(MacActionButtonStyle(.secondary))
              .disabled(
                isRunningQuery
                  || model.coreServices == nil
                  || testQuery.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
              )

              if isRunningQuery {
                ProgressView()
                  .controlSize(.small)
              }
            }

            if let testResult {
              HStack(spacing: 16) {
                LabeledContent("Engine", value: testResult.usedFTSIndex ? "SQLite FTS5" : "Linear Scan Fallback")
                LabeledContent("Latency", value: formattedMilliseconds(testResult.latencyMilliseconds))
                LabeledContent("Matches", value: testResult.results.count.formatted())
              }
              .font(.caption)

              if testResult.results.isEmpty {
                Text("No matches found.")
                  .font(.caption)
                  .foregroundStyle(MacDesignTokens.Colors.textMuted)
              } else {
                Divider()
                ForEach(Array(testResult.results.prefix(20))) { match in
                  VStack(alignment: .leading, spacing: 4) {
                    HStack(spacing: 8) {
                      Text(match.role.rawValue.uppercased())
                        .font(.caption2.weight(.bold).monospaced())
                        .padding(.horizontal, 6)
                        .padding(.vertical, 2)
                        .background(MacDesignTokens.Colors.accentSoft, in: Capsule())
                        .foregroundStyle(MacDesignTokens.Colors.accent)

                      Text(match.title)
                        .font(.subheadline.weight(.semibold))
                        .lineLimit(1)

                      Spacer()

                      Text(match.messageID?.rawValue ?? "title")
                        .font(.caption2.monospaced())
                        .foregroundStyle(MacDesignTokens.Colors.textMuted)
                        .textSelection(.enabled)
                    }
                    Text(match.snippet)
                      .font(.caption)
                      .foregroundStyle(MacDesignTokens.Colors.textMuted)
                      .lineLimit(3)
                    Text("Conversation: \(match.conversationID.rawValue)")
                      .font(.caption2.monospaced())
                      .foregroundStyle(MacDesignTokens.Colors.textMuted.opacity(0.8))
                      .textSelection(.enabled)
                  }
                  .padding(.vertical, 4)
                  Divider()
                }
              }
            }
          }
          .padding(8)
        }
      }
      .padding(4)
    }
    .task {
      await reloadStatus()
    }
    .onChange(of: purchases.hasPro) { _, _ in
      Task { await reloadStatus() }
    }
    .confirmationDialog(
      "Clear search index?",
      isPresented: $confirmClear,
      titleVisibility: .visible
    ) {
      Button("Clear Index", role: .destructive) {
        Task { await clearIndex() }
      }
      Button("Cancel", role: .cancel) {}
    } message: {
      Text("Deletes the derived SQLite FTS5 index files. Conversations are untouched and can be reindexed anytime.")
    }
  }

  private func phaseLabel(for status: ConversationSearchIndexStatus) -> String {
    if status.phase == .indexing, let progress = status.progress, progress.total > 0 {
      return "Indexing (\(progress.processed)/\(progress.total))"
    }
    return status.phase.displayTitle
  }

  private func formattedBytes(_ bytes: Int64) -> String {
    ByteCountFormatter.string(fromByteCount: max(0, bytes), countStyle: .file)
  }

  private func formattedMilliseconds(_ value: Double) -> String {
    value < 1 ? String(format: "%.2f ms", value) : String(format: "%.1f ms", value)
  }

  private func reloadStatus() async {
    guard let store = model.coreServices?.conversationStore else {
      status = nil
      return
    }
    status = await store.searchIndexStatus()
  }

  private func reconcileIndex() async {
    guard let store = model.coreServices?.conversationStore else { return }
    isWorking = true
    actionStatus = nil
    actionError = nil
    defer { isWorking = false }
    if let chats = model.chats {
      await chats.reconcileSearchIndex()
    } else {
      await store.reconcileSearchIndex()
    }
    await reloadStatus()
    if let status {
      actionStatus = "Reconciled: \(status.statistics.indexedConversationCount)/\(status.eligibleConversationCount) chats indexed."
    }
  }

  private func rebuildIndex() async {
    guard let store = model.coreServices?.conversationStore else { return }
    isWorking = true
    actionStatus = nil
    actionError = nil
    defer { isWorking = false }
    do {
      if let chats = model.chats {
        try await chats.rebuildSearchIndex()
      } else {
        try await store.rebuildSearchIndex()
      }
      await reloadStatus()
      if let status {
        let duration = status.statistics.lastRebuildDurationMilliseconds.map(formattedMilliseconds) ?? "—"
        actionStatus = "Rebuilt index for \(status.statistics.indexedConversationCount) chats in \(duration)."
      }
    } catch {
      actionError = error.localizedDescription
    }
  }

  private func clearIndex() async {
    guard let store = model.coreServices?.conversationStore else { return }
    isWorking = true
    actionStatus = nil
    actionError = nil
    defer { isWorking = false }
    do {
      if let chats = model.chats {
        try await chats.clearSearchIndex()
      } else {
        try await store.clearSearchIndex()
      }
      testResult = nil
      await reloadStatus()
      actionStatus = "Cleared derived SQLite FTS5 index."
    } catch {
      actionError = error.localizedDescription
    }
  }

  private func runTestQuery() async {
    guard let store = model.coreServices?.conversationStore else { return }
    let trimmed = testQuery.trimmingCharacters(in: .whitespacesAndNewlines)
    guard !trimmed.isEmpty else { return }
    isRunningQuery = true
    defer { isRunningQuery = false }
    testResult = await store.searchFullTextWithMetrics(trimmed, limit: 50)
    await reloadStatus()
  }
}

// MARK: - Seed Data Tab

@MainActor
private struct MacSeedDataTab: View {
  private enum DatasetPreset: String, CaseIterable, Identifiable {
    case fullWorkspace
    case rendererOnly
    case minimal

    var id: String { rawValue }

    var title: String {
      switch self {
      case .fullWorkspace: "Full Realistic Workspace (5 chats)"
      case .rendererOnly: "Renderer All-in-One Only (10-turn chat)"
      case .minimal: "Minimal Smoke Set (2 chats)"
      }
    }

    var description: String {
      switch self {
      case .fullWorkspace:
        "10-turn all-features renderer chat + 4 realistic companion chats, 4 projects, 5 library files + 2 PNG charts, and 14-day telemetry."
      case .rendererOnly:
        "Focuses on \"\(BYOKSeedFixtures.rendererAllInOneTitle)\" covering every Markdown, code, table, math, callout, Mermaid, image, MCP, and error state."
      case .minimal:
        "2 concise realistic chats for quick sidebar, FTS5 search, and workspace checks."
      }
    }
  }

  let model: MacAppModel

  @State private var mode: BYOKSeedFixtures.SeedMode = .append
  @State private var datasetPreset: DatasetPreset = .fullWorkspace
  @State private var selection = BYOKSeedFixtures.SeedSelection(
    includeConversations: true,
    includeProjects: true,
    includeLibrary: true,
    includeTelemetry: true,
    includeMCPServers: false
  )
  @State private var preserveProvidersOnReset = true
  @State private var confirmResetAndSeed = false
  @State private var isWorking = false
  @State private var statusMessage: String?
  @State private var errorMessage: String?

  var body: some View {
    ScrollView {
      VStack(alignment: .leading, spacing: 16) {
        GroupBox("Quick Renderer Stress Test") {
          VStack(alignment: .leading, spacing: 10) {
            Text("One-click non-destructive seed (replaces prior copy by title) for \"\(BYOKSeedFixtures.rendererAllInOneTitle)\" or \"\(BYOKSeedFixtures.markdownTortureTestTitle)\".")
              .font(.caption)
              .foregroundStyle(MacDesignTokens.Colors.textMuted)

            HStack(spacing: 10) {
              Button("Seed Renderer All-in-One Chat", systemImage: "sparkles.rectangle.stack.fill") {
                Task { await seedQuickConversation(BYOKSeedFixtures.rendererAllInOneConversation(referenceDate: Date())) }
              }
              .buttonStyle(MacActionButtonStyle(.primary))
              .disabled(isWorking || model.coreServices == nil)

              Button("Seed Markdown Feature Torture Test", systemImage: "doc.richtext.fill") {
                Task { await seedQuickConversation(BYOKSeedFixtures.markdownTortureTestConversation(referenceDate: Date())) }
              }
              .buttonStyle(MacActionButtonStyle(.secondary))
              .disabled(isWorking || model.coreServices == nil)
            }
          }
          .padding(8)
          .frame(maxWidth: .infinity, alignment: .leading)
        }

        GroupBox("Mode & Dataset") {
          VStack(alignment: .leading, spacing: 12) {
            Picker("Seed Mode", selection: $mode) {
              ForEach(BYOKSeedFixtures.SeedMode.allCases) { option in
                Text(option.title).tag(option)
              }
            }
            .pickerStyle(.segmented)

            Text(mode.summary)
              .font(.caption)
              .foregroundStyle(MacDesignTokens.Colors.textMuted)

            Picker("Dataset", selection: $datasetPreset) {
              ForEach(DatasetPreset.allCases) { option in
                Text(option.title).tag(option)
              }
            }

            Text(datasetPreset.description)
              .font(.caption)
              .foregroundStyle(MacDesignTokens.Colors.textMuted)

            if mode == .resetAndSeed {
              Toggle(
                "Keep Configured Provider Accounts & Keychain API Keys",
                isOn: $preserveProvidersOnReset
              )
              .font(.callout)
            }
          }
          .padding(8)
          .frame(maxWidth: .infinity, alignment: .leading)
        }

        GroupBox("What to Seed") {
          VStack(alignment: .leading, spacing: 10) {
            Toggle(
              conversationsToggleLabel,
              isOn: $selection.includeConversations
            )
            Toggle(
              "Projects (4 realistic projects with instructions, presets & assigned chats)",
              isOn: $selection.includeProjects
            )
            Toggle(
              "Library Items (5 Markdown/JSON/Swift/CSV files + 2 rendered PNG charts)",
              isOn: $selection.includeLibrary
            )
            Toggle(
              "Telemetry Events (14 days of multi-model analytics, MCP & diagnostic events)",
              isOn: $selection.includeTelemetry
            )
            Toggle(
              "MCP Servers (3 disabled mock configs: GitHub Workspace, Web Research, Linear Tracker)",
              isOn: $selection.includeMCPServers
            )
          }
          .padding(8)
          .frame(maxWidth: .infinity, alignment: .leading)
        }

        GroupBox("Actions") {
          VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 10) {
              if mode == .resetAndSeed {
                Button("Reset & Seed Workspace…", systemImage: "arrow.counterclockwise.circle.fill") {
                  confirmResetAndSeed = true
                }
                .buttonStyle(MacActionButtonStyle(.secondary))
                .disabled(isWorking || model.coreServices == nil || selection.isEmpty)
              } else {
                Button("Append / Merge Selected Data", systemImage: "tray.and.arrow.down.fill") {
                  Task { await runSeed(resetFirst: false) }
                }
                .buttonStyle(MacActionButtonStyle(.secondary))
                .disabled(isWorking || model.coreServices == nil || selection.isEmpty)
              }

              Button("Reload Workspace", systemImage: "arrow.clockwise") {
                Task { await reloadWorkspace() }
              }
              .buttonStyle(MacActionButtonStyle(.secondary))
              .disabled(isWorking || model.coreServices == nil)

              if isWorking {
                ProgressView()
                  .controlSize(.small)
              }
              Spacer()
            }

            if let statusMessage {
              Text(statusMessage)
                .font(.caption)
                .foregroundStyle(MacDesignTokens.Colors.accent)
            }
            if let errorMessage {
              Text(errorMessage)
                .font(.caption)
                .foregroundStyle(.red)
            }
          }
          .padding(8)
        }
      }
      .padding(4)
    }
    .confirmationDialog(
      "Reset local workspace and seed selected data?",
      isPresented: $confirmResetAndSeed,
      titleVisibility: .visible
    ) {
      Button("Reset & Seed", role: .destructive) {
        Task { await runSeed(resetFirst: true) }
      }
      Button("Cancel", role: .cancel) {}
    } message: {
      Text(
        preserveProvidersOnReset
          ? "Deletes existing chats, projects, Library files, and telemetry on this Mac before seeding. Your configured provider accounts and Keychain API keys will be kept."
          : "Deletes existing chats, projects, Library files, MCP servers, and telemetry on this Mac before seeding."
      )
    }
  }

  private var conversationsToggleLabel: String {
    switch datasetPreset {
    case .fullWorkspace:
      "Conversations (1 all-in-one 10-turn chat + 4 realistic companion chats)"
    case .rendererOnly:
      "Conversations (1 all-in-one 10-turn renderer showcase chat)"
    case .minimal:
      "Conversations (2 concise realistic chats)"
    }
  }

  private func conversationsForCurrentPreset(referenceDate now: Date) -> [BYOKSeedFixtures.SeedConversationSpec] {
    switch datasetPreset {
    case .fullWorkspace:
      BYOKSeedFixtures.allConversations(referenceDate: now)
    case .rendererOnly:
      [
        BYOKSeedFixtures.rendererAllInOneConversation(referenceDate: now),
        BYOKSeedFixtures.markdownTortureTestConversation(referenceDate: now),
      ]
    case .minimal:
      BYOKSeedFixtures.minimalConversations(referenceDate: now)
    }
  }

  private func seedQuickConversation(_ spec: BYOKSeedFixtures.SeedConversationSpec) async {
    guard let services = model.coreServices else { return }
    isWorking = true
    statusMessage = nil
    errorMessage = nil
    defer { isWorking = false }

    do {
      let now = Date()
      let target = resolvedSeedTarget()
      let conversationID = try await upsertSeedConversation(
        spec,
        offsetIndex: 0,
        referenceDate: now,
        target: target,
        services: services
      )
      if let projectKey = spec.projectKey,
        let projectSpec = BYOKSeedFixtures.projects.first(where: { $0.key == projectKey })
      {
        let existingProjects = await services.projectWorkspace.snapshot().projects
        let project: ChatProject
        if let existing = existingProjects.first(where: {
          $0.name.lowercased() == projectSpec.name.lowercased()
        }) {
          project = existing
        } else {
          let presets = projectSpec.promptPresets.map {
            ProjectPromptPreset(id: $0.id, name: $0.name, prompt: $0.prompt)
          }
          project = try await services.projectWorkspace.createProject(
            name: projectSpec.name,
            symbolName: projectSpec.symbolName,
            accentID: projectSpec.accentID,
            accountID: model.providers?.accounts.first?.id,
            modelID: model.providers?.accounts.first?.defaultModelID,
            instructions: projectSpec.instructions,
            promptPresets: presets
          )
        }
        try await services.projectWorkspace.assignConversation(conversationID, to: project.id)
      }
      try await model.reloadAfterDataMutation()
      await model.chats?.reconcileSearchIndex()
      await model.chats?.loadConversation(conversationID)
      statusMessage = "Seeded \"\(spec.title)\" (\(spec.turns.count) turns) at the top of Recent."
    } catch {
      errorMessage = error.localizedDescription
    }
  }

  private func runSeed(resetFirst: Bool) async {
    guard let services = model.coreServices else { return }
    isWorking = true
    statusMessage = nil
    errorMessage = nil
    defer { isWorking = false }

    do {
      let now = Date()
      let target = resolvedSeedTarget()
      var seededSummary: [String] = []

      if resetFirst {
        try await services.conversationStore.deleteAllConversations()
        let existingProjects = await services.projectWorkspace.snapshot().projects
        for project in existingProjects {
          try await services.projectWorkspace.deleteProject(project.id)
        }
        let existingLibraryIDs = Set(await services.libraryStore.entries().map(\.id))
        if !existingLibraryIDs.isEmpty {
          try await services.libraryStore.deleteEntries(existingLibraryIDs)
        }
        if !preserveProvidersOnReset || selection.includeMCPServers {
          let existingServers = await services.mcpWorkspace.allServers()
          for server in existingServers {
            try await services.mcpWorkspace.deleteServer(server.id)
          }
        }
        await services.telemetryRecorder.clearAllTelemetry()
        seededSummary.append(preserveProvidersOnReset ? "reset workspace (kept providers)" : "reset workspace")
      }

      var createdConversationsByProject: [String: [ConversationID]] = [:]
      var createdConversationIDs: [ConversationID] = []

      if selection.includeConversations {
        let fixtures = conversationsForCurrentPreset(referenceDate: now)
        var totalTurns = 0

        for (conversationOffset, spec) in fixtures.enumerated() {
          let conversationID = try await upsertSeedConversation(
            spec,
            offsetIndex: conversationOffset,
            referenceDate: now,
            target: target,
            services: services
          )
          createdConversationIDs.append(conversationID)
          if let projectKey = spec.projectKey {
            createdConversationsByProject[projectKey, default: []].append(conversationID)
          }
          totalTurns += spec.turns.count
        }
        seededSummary.append("\(createdConversationIDs.count) conversations (\(totalTurns) turns)")
      }

      if selection.includeProjects {
        let existingProjects = await services.projectWorkspace.snapshot().projects
        var projectsByName = Dictionary(
          existingProjects.map { ($0.name.lowercased(), $0) },
          uniquingKeysWith: { first, _ in first }
        )
        var createdCount = 0
        var reusedCount = 0

        for spec in BYOKSeedFixtures.projects {
          let project: ChatProject
          if let existing = projectsByName[spec.name.lowercased()] {
            project = existing
            reusedCount += 1
          } else {
            let presets = spec.promptPresets.map {
              ProjectPromptPreset(id: $0.id, name: $0.name, prompt: $0.prompt)
            }
            let created = try await services.projectWorkspace.createProject(
              name: spec.name,
              symbolName: spec.symbolName,
              accentID: spec.accentID,
              accountID: model.providers?.accounts.first?.id,
              modelID: model.providers?.accounts.first?.defaultModelID,
              instructions: spec.instructions,
              promptPresets: presets
            )
            projectsByName[spec.name.lowercased()] = created
            project = created
            createdCount += 1
          }

          for conversationID in createdConversationsByProject[spec.key] ?? [] {
            try await services.projectWorkspace.assignConversation(conversationID, to: project.id)
          }
        }
        if reusedCount > 0 {
          seededSummary.append("\(createdCount) new / \(reusedCount) existing projects")
        } else {
          seededSummary.append("\(createdCount) projects")
        }
      }

      if selection.includeLibrary {
        var addedFiles = 0
        for file in BYOKSeedFixtures.libraryFiles {
          if let data = file.content.data(using: .utf8) {
            _ = try await services.libraryStore.add(
              filename: file.filename,
              mimeType: file.mimeType,
              data: data
            )
            addedFiles += 1
          }
        }
        for samplePNG in MacSeedPNGGenerator.sampleImages() {
          _ = try await services.libraryStore.add(
            filename: samplePNG.filename,
            mimeType: "image/png",
            data: samplePNG.data
          )
          addedFiles += 1
        }
        seededSummary.append("\(addedFiles) library items")
      }

      if selection.includeMCPServers {
        var addedServers = 0
        for spec in BYOKSeedFixtures.mcpServers {
          guard let endpoint = URL(string: spec.endpointURLString) else { continue }
          let server = MCPRemoteServer(
            id: spec.id,
            name: spec.name,
            endpoint: endpoint,
            authentication: MCPAuthentication(kind: spec.authKind, headerName: spec.headerName),
            isEnabled: false,
            createdAt: now,
            updatedAt: now
          )
          try await services.mcpWorkspace.upsertServer(server)
          addedServers += 1
        }
        seededSummary.append("\(addedServers) disabled MCP servers")
      }

      if selection.includeTelemetry {
        let events = BYOKSeedFixtures.telemetryEvents(
          referenceDate: now,
          conversationIDs: createdConversationIDs,
          primaryProviderID: target.providerID,
          primaryAccountID: target.accountID,
          primaryModelID: target.modelID
        )
        for event in events {
          await services.telemetryRecorder.record(event)
        }
        await services.telemetryRecorder.performMaintenance(referenceDate: now)
        seededSummary.append("\(events.count) telemetry events (14 days)")
      }

      try await model.reloadAfterDataMutation()
      await model.chats?.reconcileSearchIndex()
      statusMessage = "Completed: \(seededSummary.joined(separator: ", "))."
    } catch {
      errorMessage = error.localizedDescription
    }
  }

  private func upsertSeedConversation(
    _ spec: BYOKSeedFixtures.SeedConversationSpec,
    offsetIndex: Int,
    referenceDate now: Date,
    target: (providerID: ProviderID, accountID: ProviderAccountID, modelID: ModelID),
    services: BYOKCoreServices
  ) async throws -> ConversationID {
    let existing = await services.conversationStore.conversationSummaries()
    for summary in existing where summary.title == spec.title {
      try await services.conversationStore.deleteConversation(summary.id)
    }

    let conversation = try await services.conversationStore.createConversation(
      providerID: target.providerID,
      accountID: target.accountID,
      modelID: target.modelID,
      systemPrompt: spec.systemPrompt
    )

    let baseDate = now.addingTimeInterval(Double(-3_600 * (offsetIndex + 1)))
    for (turnOffset, turnSpec) in spec.turns.enumerated() {
      let turnDate = baseDate.addingTimeInterval(Double(turnOffset * 180))
      let turn = try await services.conversationStore.beginTurn(
        conversationID: conversation.id,
        userText: turnSpec.prompt,
        at: turnDate
      )

      for (roundOffset, round) in turnSpec.toolRounds.enumerated() {
        _ = try await services.conversationStore.appendToolRound(
          conversationID: conversation.id,
          messageID: turn.assistantMessage.id,
          round: round,
          at: turnDate.addingTimeInterval(Double(roundOffset + 1) * 1.5)
        )
      }

      let completionDate = turnDate.addingTimeInterval(
        Double(max(3, turnSpec.reasoningDurationSeconds ?? 4))
      )
      switch turnSpec.outcome {
      case .complete:
        var metadata: [String: String] = [
          ChatBilling.costKey: turnSpec.cost,
          ChatBilling.accuracyKey: ChatCostAccuracy.providerReported.rawValue,
          ChatBilling.modelRequestCountKey: String(max(1, turnSpec.toolRounds.count + 1)),
        ]
        if let duration = turnSpec.reasoningDurationSeconds {
          metadata["reasoningDurationSeconds"] = String(duration)
        }
        let response = ProviderResponse(
          text: turnSpec.answer,
          reasoning: turnSpec.reasoning,
          providerID: target.providerID,
          accountID: target.accountID,
          modelID: target.modelID,
          finishReason: "stop",
          usage: ProviderUsage(
            inputTokens: turnSpec.inTokens,
            outputTokens: turnSpec.outTokens,
            cachedInputTokens: turnSpec.inTokens / 3,
            reasoningTokens: turnSpec.reasoning.isEmpty ? 0 : turnSpec.reasoningTokens
          ),
          metadata: metadata,
          citations: turnSpec.citations
        )
        _ = try await services.conversationStore.completeMessage(
          conversationID: conversation.id,
          messageID: turn.assistantMessage.id,
          response: response,
          at: completionDate
        )

      case .cancelled:
        _ = try await services.conversationStore.cancelMessage(
          conversationID: conversation.id,
          messageID: turn.assistantMessage.id,
          content: turnSpec.answer,
          reasoning: turnSpec.reasoning,
          at: completionDate
        )

      case .failed(let error):
        _ = try await services.conversationStore.failMessage(
          conversationID: conversation.id,
          messageID: turn.assistantMessage.id,
          content: turnSpec.answer,
          reasoning: turnSpec.reasoning,
          error: error,
          at: completionDate
        )
      }
    }

    try await services.conversationStore.renameConversation(conversation.id, title: spec.title)
    return conversation.id
  }

  private func reloadWorkspace() async {
    isWorking = true
    statusMessage = nil
    errorMessage = nil
    defer { isWorking = false }
    do {
      try await model.reloadAfterDataMutation()
      statusMessage = "Workspace reloaded."
    } catch {
      errorMessage = error.localizedDescription
    }
  }

  private func resolvedSeedTarget() -> (providerID: ProviderID, accountID: ProviderAccountID, modelID: ModelID) {
    if let providers = model.providers {
      if let preferred = providers.preferredTarget(), let account = providers.account(preferred.accountID) {
        return (account.providerID, account.id, preferred.modelID)
      }
      if let first = providers.accounts.first {
        let modelID = first.defaultModelID
          ?? providers.models(for: first.id).first?.model.id
          ?? ModelID(rawValue: "claude-sonnet-4-5")
        return (first.providerID, first.id, modelID)
      }
    }
    return (
      BuiltInProviders.anthropicID,
      ProviderAccountID(rawValue: "seed-debug-account"),
      ModelID(rawValue: "claude-sonnet-4-5")
    )
  }
}

/// Programmatic AppKit PNG generator for macOS Library seed images (zero Release overhead).
@MainActor
private enum MacSeedPNGGenerator {
  static func sampleImages() -> [(filename: String, data: Data)] {
    var images: [(String, Data)] = []
    if let chart = renderLatencyChartPNG() {
      images.append(("latency-p95-benchmark.png", chart))
    }
    if let diagram = renderSyncDiagramPNG() {
      images.append(("sync-pipeline-diagram.png", diagram))
    }
    return images
  }

  private static func renderPNG(width: Int, height: Int, draw: (CGSize) -> Void) -> Data? {
    guard let rep = NSBitmapImageRep(
      bitmapDataPlanes: nil,
      pixelsWide: width,
      pixelsHigh: height,
      bitsPerSample: 8,
      samplesPerPixel: 4,
      hasAlpha: true,
      isPlanar: false,
      colorSpaceName: .deviceRGB,
      bytesPerRow: 0,
      bitsPerPixel: 0
    ) else { return nil }
    rep.size = NSSize(width: width, height: height)
    guard let context = NSGraphicsContext(bitmapImageRep: rep) else { return nil }
    NSGraphicsContext.saveGraphicsState()
    NSGraphicsContext.current = context
    draw(CGSize(width: width, height: height))
    NSGraphicsContext.restoreGraphicsState()
    return rep.representation(using: .png, properties: [:])
  }

  private static func renderLatencyChartPNG() -> Data? {
    renderPNG(width: 720, height: 420) { size in
      NSColor(calibratedRed: 0.08, green: 0.10, blue: 0.14, alpha: 1).setFill()
      NSBezierPath(rect: NSRect(origin: .zero, size: size)).fill()

      let titleAttrs: [NSAttributedString.Key: Any] = [
        .font: NSFont.systemFont(ofSize: 22, weight: .semibold),
        .foregroundColor: NSColor.white,
      ]
      ("Median Time to First Token (ms)" as NSString).draw(at: NSPoint(x: 36, y: 364), withAttributes: titleAttrs)

      let bars: [(String, CGFloat, NSColor)] = [
        ("Ollama Qwen3", 0.29, NSColor(calibratedRed: 0.24, green: 0.78, blue: 0.62, alpha: 1)),
        ("Gemini Flash", 0.34, NSColor(calibratedRed: 0.25, green: 0.62, blue: 0.98, alpha: 1)),
        ("Claude Sonnet", 0.74, NSColor(calibratedRed: 0.56, green: 0.45, blue: 0.96, alpha: 1)),
        ("GPT-5.2", 0.88, NSColor(calibratedRed: 0.95, green: 0.58, blue: 0.26, alpha: 1)),
      ]
      let labelAttrs: [NSAttributedString.Key: Any] = [
        .font: NSFont.systemFont(ofSize: 15, weight: .medium),
        .foregroundColor: NSColor(white: 0.84, alpha: 1),
      ]
      for (index, item) in bars.enumerated() {
        let y = CGFloat(280 - index * 68)
        (item.0 as NSString).draw(at: NSPoint(x: 36, y: y + 10), withAttributes: labelAttrs)
        let barWidth = max(48, item.1 * 420)
        let barRect = NSRect(x: 200, y: y + 6, width: barWidth, height: 28)
        item.2.setFill()
        NSBezierPath(roundedRect: barRect, xRadius: 8, yRadius: 8).fill()
      }
    }
  }

  private static func renderSyncDiagramPNG() -> Data? {
    renderPNG(width: 720, height: 360) { size in
      NSColor(calibratedRed: 0.09, green: 0.11, blue: 0.15, alpha: 1).setFill()
      NSBezierPath(rect: NSRect(origin: .zero, size: size)).fill()

      let titleAttrs: [NSAttributedString.Key: Any] = [
        .font: NSFont.systemFont(ofSize: 22, weight: .semibold),
        .foregroundColor: NSColor.white,
      ]
      ("Local-First Storage & Sync Topology" as NSString).draw(at: NSPoint(x: 36, y: 304), withAttributes: titleAttrs)

      let boxes: [(String, CGFloat, NSColor)] = [
        ("Keychain", 40, NSColor(calibratedRed: 0.22, green: 0.52, blue: 0.95, alpha: 0.26)),
        ("Shards + FTS5", 260, NSColor(calibratedRed: 0.52, green: 0.38, blue: 0.92, alpha: 0.26)),
        ("Provider API", 480, NSColor(calibratedRed: 0.20, green: 0.72, blue: 0.56, alpha: 0.26)),
      ]
      let boxLabelAttrs: [NSAttributedString.Key: Any] = [
        .font: NSFont.systemFont(ofSize: 16, weight: .semibold),
        .foregroundColor: NSColor.white,
      ]
      for box in boxes {
        let rect = NSRect(x: box.1, y: 130, width: 196, height: 92)
        box.2.setFill()
        let path = NSBezierPath(roundedRect: rect, xRadius: 14, yRadius: 14)
        path.fill()
        NSColor(white: 1, alpha: 0.22).setStroke()
        path.lineWidth = 1.5
        path.stroke()
        (box.0 as NSString).draw(at: NSPoint(x: box.1 + 24, y: 166), withAttributes: boxLabelAttrs)
      }
    }
  }
}

// MARK: - Provider Console & Inspector

@MainActor
private struct MacProviderConsoleTab: View {
  let model: MacAppModel

  @State private var selectedAccountID: ProviderAccountID?
  @State private var selectedModelID: ModelID?
  @State private var prompt = "Respond in one concise sentence confirming native macOS streaming works."
  @State private var includeReasoning = false
  @State private var visibleText = ""
  @State private var reasoningText = ""
  @State private var consoleStatus = "Idle"
  @State private var actionFeedback: String?
  @State private var isTesting = false
  @State private var streamTask: Task<Void, Never>?
  @State private var streamRevision: UInt64 = 0

  private var providers: MacProviderModel? { model.providers }
  private var accounts: [ProviderAccount] { providers?.accounts ?? [] }

  private var selectedAccount: ProviderAccount? {
    guard let selectedAccountID else { return nil }
    return accounts.first { $0.id == selectedAccountID }
  }

  private var availableModels: [AccountModelRecord] {
    guard let providers, let selectedAccountID else { return [] }
    return providers.models(for: selectedAccountID, includeHidden: true)
  }

  var body: some View {
    ScrollView {
      VStack(alignment: .leading, spacing: 16) {
        GroupBox("Configured Account Inspector") {
          VStack(alignment: .leading, spacing: 10) {
            if accounts.isEmpty {
              Text("No provider connections configured yet. Add one in Settings → Connections.")
                .foregroundStyle(MacDesignTokens.Colors.textMuted)
            } else {
              HStack(spacing: 12) {
                Picker("Account", selection: $selectedAccountID) {
                  Text("Select account").tag(ProviderAccountID?.none)
                  ForEach(accounts) { account in
                    Text("\(account.label) (\(account.kind.displayName))")
                      .tag(Optional(account.id))
                  }
                }
                .onChange(of: selectedAccountID) { _, newValue in
                  syncDefaultModelSelection(for: newValue)
                }

                Picker("Model", selection: $selectedModelID) {
                  Text("Select model").tag(ModelID?.none)
                  ForEach(availableModels) { record in
                    Text(record.model.displayName).tag(Optional(record.model.id))
                  }
                }
              }

              if let account = selectedAccount, let providers {
                let definition = account.definition
                let resolvedBaseURL = account.baseURLOverride ?? definition.defaultBaseURL
                Divider()
                HStack(alignment: .top, spacing: 20) {
                  VStack(alignment: .leading, spacing: 6) {
                    LabeledContent("Kind", value: account.kind.displayName)
                    LabeledContent("Provider ID", value: account.providerID.rawValue)
                    LabeledContent("Status", value: providers.isReady(account) ? "Ready" : (account.isEnabled ? "Needs setup" : "Disabled"))
                    LabeledContent("Credential", value: providers.hasCredential(account.id) ? "Stored in Keychain" : (definition.requiresCredential ? "Missing" : "Optional"))
                    LabeledContent("API Family", value: definition.apiFamily.rawValue)
                    LabeledContent("Auth", value: authDescription(definition.authentication))
                  }
                  .frame(maxWidth: .infinity, alignment: .leading)

                  VStack(alignment: .leading, spacing: 6) {
                    LabeledContent("Resolved Base URL") {
                      Text(resolvedBaseURL.absoluteString)
                        .font(.caption.monospaced())
                        .textSelection(.enabled)
                    }
                    LabeledContent("Chat Path", value: definition.chatCompletionsPath)
                    LabeledContent("Models Path", value: definition.modelsPath ?? "None")
                    LabeledContent("Models Loaded", value: availableModels.count.formatted())
                    if let selectedModelID {
                      let caps = providers.capabilities(accountID: account.id, modelID: selectedModelID)
                      LabeledContent("Capabilities", value: capabilitySummary(caps))
                    }
                  }
                  .frame(maxWidth: .infinity, alignment: .leading)
                }

                HStack(spacing: 10) {
                  Button("Test Connection", systemImage: "checkmark.shield") {
                    Task { await runConnectionTest() }
                  }
                  .buttonStyle(MacActionButtonStyle(.secondary))
                  .disabled(isTesting || selectedAccountID == nil)

                  Button("Refresh Models", systemImage: "arrow.clockwise") {
                    Task { await runModelDiscovery() }
                  }
                  .buttonStyle(MacActionButtonStyle(.secondary))
                  .disabled(isTesting || selectedAccountID == nil || definition.modelsPath == nil)

                  if isTesting {
                    ProgressView()
                      .controlSize(.small)
                  }
                  Spacer()
                }
                .padding(.top, 4)

                if let actionFeedback {
                  Text(actionFeedback)
                    .font(.caption)
                    .foregroundStyle(MacDesignTokens.Colors.textMuted)
                }
              }
            }
          }
          .padding(8)
        }

        GroupBox("Quick Live Stream Console") {
          VStack(alignment: .leading, spacing: 10) {
            TextEditor(text: $prompt)
              .font(.body)
              .frame(height: 68)
              .overlay {
                RoundedRectangle(cornerRadius: 6)
                  .stroke(MacDesignTokens.Colors.separator, lineWidth: 1)
              }

            HStack(spacing: 10) {
              Toggle("Request reasoning", isOn: $includeReasoning)
              Spacer()
              Button("Stream", systemImage: "paperplane.fill") {
                startStream()
              }
              .buttonStyle(MacActionButtonStyle(.primary))
              .disabled(
                selectedAccountID == nil
                  || selectedModelID == nil
                  || prompt.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
                  || streamTask != nil
              )

              Button("Stop", systemImage: "stop.fill", role: .destructive) {
                stopStream()
              }
              .buttonStyle(MacActionButtonStyle(.destructive))
              .disabled(streamTask == nil)
            }

            LabeledContent("Status", value: consoleStatus)
              .font(.caption)

            if !reasoningText.isEmpty {
              DisclosureGroup("Reasoning") {
                Text(reasoningText)
                  .font(.caption.monospaced())
                  .textSelection(.enabled)
                  .frame(maxWidth: .infinity, alignment: .leading)
                  .padding(.top, 4)
              }
            }

            if !visibleText.isEmpty {
              Text(visibleText)
                .font(.body)
                .textSelection(.enabled)
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(10)
                .background(MacDesignTokens.Colors.surface, in: RoundedRectangle(cornerRadius: 8))
            }
          }
          .padding(8)
        }

        GroupBox("Registered Provider Definitions (\(providers?.definitions.count ?? 0))") {
          VStack(alignment: .leading, spacing: 6) {
            ForEach(providers?.definitions ?? []) { definition in
              HStack(spacing: 10) {
                Text(definition.displayName)
                  .font(.subheadline.weight(.medium))
                  .frame(width: 150, alignment: .leading)
                Text(definition.defaultBaseURL.absoluteString)
                  .font(.caption.monospaced())
                  .foregroundStyle(MacDesignTokens.Colors.textMuted)
                  .lineLimit(1)
                  .truncationMode(.middle)
                  .textSelection(.enabled)
                Spacer()
                Text("\(definition.apiFamily.rawValue) · \(definition.seedModels.count) seeds")
                  .font(.caption2)
                  .foregroundStyle(MacDesignTokens.Colors.textMuted)
              }
              .padding(.vertical, 2)
              Divider()
            }
          }
          .padding(8)
        }
      }
      .padding(4)
    }
    .onAppear {
      if selectedAccountID == nil {
        selectedAccountID = accounts.first?.id
        syncDefaultModelSelection(for: selectedAccountID)
      }
    }
    .onDisappear {
      stopStream()
    }
  }

  private func syncDefaultModelSelection(for accountID: ProviderAccountID?) {
    guard let accountID, let providers else {
      selectedModelID = nil
      return
    }
    selectedModelID = providers.account(accountID)?.defaultModelID
      ?? providers.models(for: accountID).first?.model.id
  }

  private func authDescription(_ auth: ProviderAuthentication) -> String {
    switch auth {
    case .bearer: "Bearer token"
    case .header(let name): "Header (\(name))"
    case .none: "None"
    }
  }

  private func capabilitySummary(_ caps: ResolvedModelCapabilities) -> String {
    var badges: [String] = []
    if caps[.reasoning] == .supported { badges.append("Reasoning") }
    if caps[.tools] == .supported { badges.append("Tools") }
    if caps[.imageInput] == .supported { badges.append("Vision") }
    if caps[.fileInput] == .supported { badges.append("Files") }
    if let ctx = caps.contextWindow { badges.append("\(ctx.formatted()) ctx") }
    if let maxOut = caps.maxOutputTokens { badges.append("\(maxOut.formatted()) out") }
    return badges.isEmpty ? "Standard text" : badges.joined(separator: " · ")
  }

  private func runConnectionTest() async {
    guard let providers, let selectedAccountID else { return }
    isTesting = true
    actionFeedback = nil
    defer { isTesting = false }
    let ok = await providers.testConnection(accountID: selectedAccountID, modelID: selectedModelID)
    actionFeedback = ok
      ? "Connection test succeeded."
      : (providers.errorMessage ?? "Connection test failed.")
  }

  private func runModelDiscovery() async {
    guard let providers, let selectedAccountID else { return }
    isTesting = true
    actionFeedback = nil
    defer { isTesting = false }
    let ok = await providers.refreshModels(accountID: selectedAccountID)
    actionFeedback = ok
      ? "Refreshed models (\(providers.models(for: selectedAccountID).count) visible)."
      : (providers.errorMessage ?? "Model refresh failed.")
  }

  private func startStream() {
    guard let services = model.coreServices,
      let accountID = selectedAccountID,
      let modelID = selectedModelID
    else { return }

    streamTask?.cancel()
    streamRevision &+= 1
    let revision = streamRevision
    let promptText = prompt.trimmingCharacters(in: .whitespacesAndNewlines)
    let wantReasoning = includeReasoning

    visibleText = ""
    reasoningText = ""
    consoleStatus = "Connecting…"

    streamTask = Task { @MainActor in
      do {
        let request = ProviderRequest(
          model: modelID,
          messages: [ProviderMessage(role: .user, content: promptText)],
          options: ProviderRequestOptions(
            reasoning: wantReasoning ? ReasoningOptions(enabled: true) : nil
          )
        )
        let stream = try await services.providerRuntime.stream(request: request, accountID: accountID)
        guard streamRevision == revision else { return }
        consoleStatus = "Streaming…"

        for try await event in stream {
          try Task.checkCancellation()
          guard streamRevision == revision else { return }
          switch event {
          case .textDelta(let delta):
            visibleText += delta
          case .reasoningDelta(let delta):
            reasoningText += delta
          case .webSearchActivity(let activity):
            if activity.status == .searching {
              consoleStatus = "Searching the web…"
            }
          case .usage(let usage):
            consoleStatus = "\(usage.inputTokens ?? 0) input · \(usage.outputTokens ?? 0) output"
          case .completed(let response):
            let finish = response.finishReason ?? "stop"
            consoleStatus = "Completed (\(finish))"
          }
        }
      } catch is CancellationError {
        guard streamRevision == revision else { return }
        consoleStatus = "Cancelled"
      } catch {
        guard streamRevision == revision else { return }
        consoleStatus = "Error: \(error.localizedDescription)"
      }

      guard streamRevision == revision else { return }
      streamTask = nil
    }
  }

  private func stopStream() {
    streamRevision &+= 1
    streamTask?.cancel()
    streamTask = nil
    if consoleStatus == "Streaming…" || consoleStatus == "Connecting…" {
      consoleStatus = "Cancelled"
    }
  }
}

// MARK: - Upsell Replays & Simulated Pro

#endif
