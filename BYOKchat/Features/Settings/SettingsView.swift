import AppFoundation
import BYOKchatProviderCore
import SwiftUI
import UniformTypeIdentifiers

struct SettingsView: View {
  @Bindable var model: AppModel
  let purchases: BYOKPurchaseStore
  var restartApp: () -> Void = {}

  private struct PendingBackupRestore: Identifiable {
    let id = UUID()
    let url: URL
  }

  @Environment(\.appFoundationTheme) private var theme
  @Environment(\.dismiss) private var dismiss
  @State private var confirmDeleteConversations = false
  @State private var confirmDeleteCredentials = false
  @State private var confirmResetAppData = false
  @State private var resetWarnings: [String]?
  @State private var showExportWizard = false
  @State private var showBackupImporter = false
  @State private var pendingRestore: PendingBackupRestore?
  @State private var showThemeUpsell = false
  @State private var showPaywall = false
  @State private var toastCenter = BYOKToastCenter()
  @AppStorage(BYOKAppAnalytics.preferenceKey) private var shareUsageData = true

  var body: some View {
    failureAlertView
      .byokToastOverlay(toastCenter)
      .onAppear {
        model.dataPortability.statusMessage = nil
      }
      .task {
        await model.dataPortability.refreshStorageUsage()
        await model.notifications.refreshAuthorizationStatus()
      }
      .onChange(of: model.dataPortability.statusMessage) { _, message in
        guard let message else { return }
        model.dataPortability.statusMessage = nil
        guard model.dataPortability.errorMessage == nil else { return }
        toastCenter.success(message)
      }
      .onChange(of: model.dataPortability.errorMessage) { _, message in
        if message != nil { toastCenter.dismiss() }
      }
      .onDisappear {
        toastCenter.dismiss()
      }
      .sheet(isPresented: $showThemeUpsell) {
        BYOKProUpsellFlow(feature: .themes)
      }
      .sheet(isPresented: $showPaywall) {
        ProPaywallView(
          purchases: purchases.manager,
          configuration: BYOKPurchaseStore.paywallConfiguration,
          initialSelectedProductID: BYOKPurchaseStore.yearlyProductID
        )
        .environment(purchases.manager)
      }
  }

  private var navigationContent: some View {
    NavigationStack {
      settingsForm
        .navigationTitle("Settings")
        .toolbar {
          ToolbarItem(placement: .topBarLeading) {
            Button("Close", systemImage: "xmark") {
              dismiss()
            }
          }
        }
    }
  }

  private var deletionConfiguredView: some View {
    navigationContent
      .alert("Delete all conversations?", isPresented: $confirmDeleteConversations) {
        Button("Cancel", role: .cancel) {}
        Button("Delete", role: .destructive) {
          Task { await model.dataPortability.deleteAllConversations() }
        }
      } message: {
        Text(
          "This removes every locally stored conversation on this device and cannot be undone. Your connections, projects, and Library files are kept."
        )
      }
      .alert("Delete all credentials?", isPresented: $confirmDeleteCredentials) {
        Button("Cancel", role: .cancel) {}
        Button("Delete", role: .destructive) {
          Task { await model.dataPortability.deleteAllCredentials() }
        }
      } message: {
        Text(
          "Connections and MCP servers remain configured, but every API key and MCP credential must be entered again."
        )
      }
      .alert("Reset all app data?", isPresented: $confirmResetAppData) {
        Button("Cancel", role: .cancel) {}
        Button("Reset App Data", role: .destructive) {
          Task {
            guard let result = await model.dataPortability.resetAllAppData() else { return }
            if result.cleanupWarnings.isEmpty {
              dismiss()
              restartApp()
            } else {
              resetWarnings = result.cleanupWarnings
            }
          }
        }
      } message: {
        Text(
          "This permanently erases all local chats, projects, Library files, connections, MCP servers, prompts, caches, telemetry, and Keychain credentials on this device, then restarts BYOKchat. Export a backup first if you want to keep your data. App Store purchases are unaffected."
        )
      }
      .alert(
        "App Data Reset with Warnings",
        isPresented: Binding(
          get: { resetWarnings != nil },
          set: { if !$0 { finishResetAfterWarnings() } }
        )
      ) {
        Button("Continue") {
          finishResetAfterWarnings()
        }
      } message: {
        Text(
          "Local app data was erased, but some cleanup steps need attention:\n\n"
            + (resetWarnings ?? []).joined(separator: "\n\n")
        )
      }
      .sheet(isPresented: $showExportWizard) {
        BackupExportWizardSheet(dataPortability: model.dataPortability) { filename in
          toastCenter.success("Exported \(filename)")
        }
      }
      .sheet(item: $pendingRestore) { pending in
        BackupRestoreWizardSheet(
          archiveURL: pending.url,
          dataPortability: model.dataPortability
        )
      }
      .fileImporter(
        isPresented: $showBackupImporter,
        allowedContentTypes: [.byokBackupArchive]
      ) { result in
        switch result {
        case .success(let url):
          Task { @MainActor in
            do {
              let stagedURL = try await BYOKBackupPolicy.stageSecurityScopedArchive(from: url)
              pendingRestore = PendingBackupRestore(url: stagedURL)
            } catch {
              BYOKAppAnalytics.reportError(
                operation: "backup_import_stage",
                component: "data",
                error: error
              )
              model.dataPortability.errorMessage = error.localizedDescription
            }
          }
        case .failure(let error):
          if (error as? CocoaError)?.code != .userCancelled {
            BYOKAppAnalytics.reportError(
              operation: "backup_import_pick",
              component: "data",
              error: error
            )
            model.dataPortability.errorMessage = error.localizedDescription
          }
        }
      }
  }

  private var failureAlertView: some View {
    deletionConfiguredView
      .alert(
        "Data Operation Failed",
        isPresented: Binding(
          get: { model.dataPortability.errorMessage != nil },
          set: { if !$0 { model.dataPortability.errorMessage = nil } }
        )
      ) {
        Button("OK") { model.dataPortability.errorMessage = nil }
      } message: {
        Text(model.dataPortability.errorMessage ?? "Unknown error")
      }
  }

  private var settingsForm: some View {
    Form {
      ProPlanSettingsSection(
        purchaseManager: purchases.manager,
        configuration: ProPlanSettingsConfiguration(sectionTitle: "Plan"),
        onUpgrade: { showPaywall = true }
      )
      .listRowBackground(theme.surfaceColor)

      Section("Theme") {
        ThemePickerView(
          manager: model.themeManager,
          title: nil,
          onRequestUpgrade: { showThemeUpsell = true }
        )
      }
      .listRowBackground(theme.surfaceColor)

      Section("AI") {
        NavigationLink {
          PromptsSettingsView(preferences: model.preferences, chats: model.chats)
        } label: {
          LabeledContent {
            Text(promptsSummaryText)
              .foregroundStyle(theme.secondaryForegroundColor)
          } label: {
            Label("Prompts", systemImage: "text.bubble")
          }
        }

        if BYOKFeatureFlags.memory {
          NavigationLink {
            MemorySettingsView(memory: model.memory, purchases: purchases)
          } label: {
            LabeledContent {
              Text(model.memory.summaryText(hasPro: purchases.hasPro))
                .foregroundStyle(theme.secondaryForegroundColor)
            } label: {
              Label("Memory", systemImage: "brain")
            }
          }
        }

        NavigationLink {
          WebAccessSettingsView(preferences: model.preferences)
        } label: {
          LabeledContent {
            Text(model.preferences.webAccessSummaryText)
              .foregroundStyle(theme.secondaryForegroundColor)
          } label: {
            Label("Web Access", systemImage: "globe")
          }
        }

        NavigationLink {
          NotificationsSettingsView(
            preferences: model.preferences,
            notifications: model.notifications
          )
        } label: {
          LabeledContent {
            Text(model.notifications.summaryText)
              .foregroundStyle(theme.secondaryForegroundColor)
          } label: {
            Label("Notifications", systemImage: "bell")
          }
        }
      }
      .listRowBackground(theme.surfaceColor)

      Section {
        NavigationLink {
          StorageManagementView(
            dataPortability: model.dataPortability,
            chats: model.chats
          )
        } label: {
          LabeledContent {
            HStack(spacing: 6) {
              if model.dataPortability.storageReport?.hasCleanupWarning == true
                || model.chats.quarantinedShardCount > 0
              {
                Image(systemName: "exclamationmark.triangle.fill")
                  .font(.footnote)
                  .foregroundStyle(Color.orange)
              }
              if let report = model.dataPortability.storageReport {
                Text(ByteCountFormatter.string(fromByteCount: report.totalBytes, countStyle: .file))
                  .foregroundStyle(theme.secondaryForegroundColor)
              } else if model.dataPortability.isMeasuringStorage {
                ProgressView()
                  .controlSize(.small)
              } else {
                Text("Calculating…")
                  .foregroundStyle(theme.secondaryForegroundColor)
              }
            }
          } label: {
            Label("Local Storage", systemImage: "internaldrive")
          }
        }

        Button("Export Backup…", systemImage: "square.and.arrow.up") {
          showExportWizard = true
        }
        Button("Import Backup…", systemImage: "square.and.arrow.down") {
          showBackupImporter = true
        }

        Button("Delete All Conversations", systemImage: "trash", role: .destructive) {
          confirmDeleteConversations = true
        }
        Button("Delete All Credentials", systemImage: "key.slash", role: .destructive) {
          confirmDeleteCredentials = true
        }
        Button("Reset All App Data", systemImage: "arrow.counterclockwise", role: .destructive) {
          confirmResetAppData = true
        }

        if model.dataPortability.isBusy {
          HStack(spacing: 10) {
            ProgressView()
            Text("Working…")
              .foregroundStyle(theme.secondaryForegroundColor)
          }
        }
      } header: {
        Text("Data")
      } footer: {
        Text(
          "Backups include chats, files, projects, connections, MCP servers, prompts, and memory. API keys and MCP credentials are never included."
        )
        .foregroundStyle(theme.secondaryForegroundColor)
      }
      .disabled(model.dataPortability.isBusy)
      .listRowBackground(theme.surfaceColor)

      if BYOKAppAnalytics.isFeatureEnabled {
        Section {
          Toggle("Share Anonymous Usage Data", isOn: $shareUsageData)
            .onChange(of: shareUsageData) { _, enabled in
              Task { await BYOKAppAnalytics.setEnabled(enabled) }
            }
        } header: {
          Text("Analytics")
        } footer: {
          Text("Sends anonymous product usage counters to help improve BYOKchat. Messages, prompts, and file names are never collected.")
            .foregroundStyle(theme.secondaryForegroundColor)
        }
        .listRowBackground(theme.surfaceColor)
      }

      Section("About") {
        if let reviewURL = AppReviewPromptController.writeReviewURL {
          Link(destination: reviewURL) {
            Label("Rate BYOKchat", systemImage: "star")
          }
        }
        Link(destination: BYOKPurchaseStore.websiteURL) {
          Label("Website", systemImage: "globe")
        }
        Link(destination: BYOKPurchaseStore.contactURL) {
          Label("Contact Us", systemImage: "envelope")
        }
        Link(destination: BYOKPurchaseStore.privacyURL) {
          Label("Privacy Policy", systemImage: "hand.raised")
        }
        Link(destination: BYOKPurchaseStore.termsURL) {
          Label("Terms of Use", systemImage: "doc.text")
        }
        LabeledContent {
          Text("\(Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "Unknown") (\(Bundle.main.object(forInfoDictionaryKey: "CFBundleVersion") as? String ?? "Unknown"))")
            .foregroundStyle(theme.secondaryForegroundColor)
        } label: {
          Label("App Version", systemImage: "info.circle")
        }
      }
      .listRowBackground(theme.surfaceColor)

      #if DEBUG
      Section("Developer") {
        NavigationLink {
          BYOKDeveloperToolsView(
            purchases: purchases,
            restartApp: {
              dismiss()
              restartApp()
            }
          )
        } label: {
          Label("Developer Tools", systemImage: "hammer")
        }
      }
      .listRowBackground(theme.surfaceColor)
      #endif
    }
    .scrollContentBackground(.hidden)
    .foregroundStyle(theme.primaryForegroundColor)
    .background(AppThemeBackground(theme: theme))
  }

  private var promptsSummaryText: String {
    let hasDefault = model.preferences.hasDefaultSystemPrompt
    let savedCount = model.preferences.globalPromptPresets.count
    switch (hasDefault, savedCount) {
    case (true, let count) where count > 0:
      return "Default · \(count) saved"
    case (true, _):
      return "Default"
    case (false, let count) where count > 0:
      return "\(count) saved"
    default:
      return "None"
    }
  }

  private func finishResetAfterWarnings() {
    guard resetWarnings != nil else { return }
    resetWarnings = nil
    dismiss()
    restartApp()
  }
}

private struct StorageManagementView: View {
  @Bindable var dataPortability: DataPortabilityModel
  @Bindable var chats: ChatManagementModel

  @Environment(\.appFoundationTheme) private var theme
  @State private var confirmPurgeQuarantined = false

  private var report: BYOKStorageUsageReport? {
    dataPortability.storageReport
  }

  private var quarantinedCount: Int {
    max(report?.quarantinedCount ?? 0, chats.quarantinedShardCount)
  }

  var body: some View {
    List {
      if let report, report.hasCleanupWarning || quarantinedCount > 0 {
        Section {
          if report.isDeviceSpaceLow {
            warningRow(
              icon: "externaldrive.badge.exclamationmark",
              title: "iPhone storage is running low",
              detail: "Less than 250 MB is available on this device. Clear cached thumbnails or remove large chats and files to avoid failed saves."
            )
          }
          if report.isStorageLarge {
            warningRow(
              icon: "internaldrive",
              title: "Local data is over 500 MB",
              detail: "Consider clearing cached thumbnails or removing older conversations and unused Library files you no longer need."
            )
          }
          if quarantinedCount > 0 {
            warningRow(
              icon: "doc.badge.exclamationmark",
              title: "\(quarantinedCount) unreadable chat \(quarantinedCount == 1 ? "file" : "files") quarantined",
              detail: "Corrupted conversation files were set aside so the rest of your history stays safe. You can remove them below to reclaim space."
            )
          }
        } header: {
          Text("Warnings")
            .foregroundStyle(theme.secondaryForegroundColor)
        }
        .listRowBackground(theme.surfaceColor)
        .listRowSeparatorTint(theme.borderColor)
      }

      Section {
        if let report {
          sizeRow("Chats (\(chats.historyConversations.count))", bytes: report.conversationsBytes)
          sizeRow("Files & Attachments", bytes: report.attachmentsBytes)
          sizeRow("Cached Thumbnails", bytes: report.thumbnailCacheBytes)
          if report.searchIndexBytes > 0 {
            sizeRow("Search Index", bytes: report.searchIndexBytes)
          }
          sizeRow("Analytics & Settings", bytes: report.analyticsBytes + report.otherBytes)
          if report.quarantinedBytes > 0 {
            sizeRow("Quarantined Files", bytes: report.quarantinedBytes)
          }
          LabeledContent("Total Used") {
            Text(formattedBytes(report.totalBytes))
              .fontWeight(.semibold)
              .foregroundStyle(theme.primaryForegroundColor)
          }
          if let available = report.availableDeviceBytes {
            LabeledContent("Available on iPhone") {
              Text(formattedBytes(available))
                .foregroundStyle(report.isDeviceSpaceLow ? Color.orange : theme.secondaryForegroundColor)
            }
          }
        } else {
          HStack(spacing: 10) {
            ProgressView()
            Text("Calculating storage…")
              .foregroundStyle(theme.secondaryForegroundColor)
          }
        }
      } header: {
        Text("Usage Breakdown")
          .foregroundStyle(theme.secondaryForegroundColor)
      } footer: {
        Text("Cached thumbnails and the search index are excluded from iCloud Backup and regenerate automatically when needed.")
          .foregroundStyle(theme.secondaryForegroundColor)
      }
      .listRowBackground(theme.surfaceColor)
      .listRowSeparatorTint(theme.borderColor)

      Section {
        Button {
          Task { await dataPortability.clearThumbnailCache() }
        } label: {
          Label("Clear Cached Thumbnails", systemImage: "photo.on.rectangle.angled")
        }
        .disabled(dataPortability.isBusy || (report?.thumbnailCacheBytes ?? 0) == 0)

        if (report?.searchIndexBytes ?? 0) > 0 {
          Button {
            Task { await dataPortability.clearSearchIndex() }
          } label: {
            Label("Clear Search Index", systemImage: "magnifyingglass")
          }
          .disabled(dataPortability.isBusy)
        }

        if quarantinedCount > 0 {
          Button(role: .destructive) {
            confirmPurgeQuarantined = true
          } label: {
            Label(
              "Remove Unreadable Shards (\(quarantinedCount))",
              systemImage: "trash"
            )
          }
          .disabled(dataPortability.isBusy)
        }
      } header: {
        Text("Cleanup")
          .foregroundStyle(theme.secondaryForegroundColor)
      } footer: {
        Text("Clearing cached thumbnails never deletes your chats, original attachments, or Library files.")
          .foregroundStyle(theme.secondaryForegroundColor)
      }
      .listRowBackground(theme.surfaceColor)
      .listRowSeparatorTint(theme.borderColor)
    }
    .listStyle(.insetGrouped)
    .scrollContentBackground(.hidden)
    .foregroundStyle(theme.primaryForegroundColor)
    .background(AppThemeBackground(theme: theme))
    .navigationTitle("Local Storage")
    .navigationBarTitleDisplayMode(.inline)
    .refreshable {
      await dataPortability.refreshStorageUsage()
    }
    .task {
      await dataPortability.refreshStorageUsage()
    }
    .alert("Remove unreadable chat files?", isPresented: $confirmPurgeQuarantined) {
      Button("Cancel", role: .cancel) {}
      Button("Remove", role: .destructive) {
        Task { await dataPortability.purgeQuarantinedConversations() }
      }
    } message: {
      Text("This permanently deletes \(quarantinedCount) quarantined file\(quarantinedCount == 1 ? "" : "s") that could not be decoded. Healthy conversations are unaffected.")
    }
  }

  private func sizeRow(_ title: String, bytes: Int64) -> some View {
    LabeledContent(title) {
      Text(formattedBytes(bytes))
        .foregroundStyle(theme.secondaryForegroundColor)
    }
  }

  private func warningRow(icon: String, title: String, detail: String) -> some View {
    HStack(alignment: .top, spacing: 10) {
      Image(systemName: icon)
        .font(.subheadline.weight(.semibold))
        .foregroundStyle(Color.orange)
        .padding(.top, 2)
      VStack(alignment: .leading, spacing: 3) {
        Text(title)
          .font(.subheadline.weight(.semibold))
          .foregroundStyle(theme.primaryForegroundColor)
        Text(detail)
          .font(.caption)
          .foregroundStyle(theme.secondaryForegroundColor)
          .fixedSize(horizontal: false, vertical: true)
      }
    }
    .padding(.vertical, 2)
  }

  private func formattedBytes(_ bytes: Int64) -> String {
    ByteCountFormatter.string(fromByteCount: max(0, bytes), countStyle: .file)
  }
}
