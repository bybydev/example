import AppKit
import BYOKchatProviderCore
import MacAppFoundation
import SwiftUI
import UniformTypeIdentifiers

struct MacDataManagementView: View {
  let app: MacAppModel
  @Bindable var data: MacDataManagementModel
  let maxHeight: CGFloat
  let measuredHeight: CGFloat?
  let onHeightChange: (CGFloat) -> Void

  @Environment(\.macAppTheme) private var theme
  @State private var toastCenter = MacToastCenter()
  @State private var pendingImportURL: URL?
  @State private var didClearCache = false
  @State private var clearCacheFeedbackTask: Task<Void, Never>?
  @State private var confirmPurgeQuarantined = false
  @State private var confirmDeleteConversations = false
  @State private var confirmResetApplication = false

  private var report: BYOKStorageUsageReport? {
    data.storageReport
  }

  private var quarantinedCount: Int {
    max(report?.quarantinedCount ?? 0, data.quarantinedShardCount)
  }

  private var conversationCount: Int {
    app.chats?.conversationSummaries.count ?? 0
  }

  private var cacheBytes: Int64 {
    (report?.thumbnailCacheBytes ?? 0) + (report?.searchIndexBytes ?? 0)
  }

  private var cacheSizeSummary: String {
    guard report != nil else { return "—" }
    return formattedBytes(cacheBytes)
  }

  private var storageSubtitle: String {
    guard let report else { return "Calculating…" }
    let chatLabel = conversationCount == 1 ? "1 chat" : "\(conversationCount) chats"
    if report.attachmentsBytes > 0 {
      return "\(chatLabel) · \(formattedBytes(report.attachmentsBytes)) files"
    }
    return chatLabel
  }

  var body: some View {
    MacSettingsTabScrollContainer(
      maxHeight: maxHeight,
      measuredHeight: measuredHeight,
      onHeightChange: onHeightChange
    ) {
      VStack(alignment: .leading, spacing: 12) {
        storageSection
        backupSection
        destructiveActionsSection
      }
      .padding(.top, 8)
      .padding(.bottom, 4)
    }
    .macToastOverlay(toastCenter, topInset: 8)
    .onAppear {
      if let status = data.statusMessage {
        data.statusMessage = nil
        toastCenter.showStatus(status)
      }
    }
    .onChange(of: data.statusMessage) { _, message in
      guard let message else { return }
      data.statusMessage = nil
      guard data.errorMessage == nil else { return }
      toastCenter.showStatus(message)
    }
    .onChange(of: data.errorMessage) { _, message in
      if message != nil { toastCenter.dismiss() }
    }
    .onDisappear {
      toastCenter.dismiss()
      clearCacheFeedbackTask?.cancel()
      clearCacheFeedbackTask = nil
      didClearCache = false
    }
    .task {
      await data.refreshStorageUsage()
    }
    .confirmationDialog(
      "Import Backup",
      isPresented: Binding(
        get: { pendingImportURL != nil },
        set: { if !$0 { pendingImportURL = nil } }
      ),
      titleVisibility: .visible
    ) {
      Button("Merge with Existing") {
        runPendingImport(strategy: .keepExisting)
      }
      Button("Replace Existing", role: .destructive) {
        runPendingImport(strategy: .replaceExisting)
      }
      Button("Cancel", role: .cancel) { pendingImportURL = nil }
    } message: {
      Text("Merge keeps existing local data where possible. Replace uses the backup as the authoritative state. Credentials are never imported.")
    }
    .confirmationDialog(
      "Remove corrupted chat files?",
      isPresented: $confirmPurgeQuarantined,
      titleVisibility: .visible
    ) {
      Button("Remove Files", role: .destructive) {
        Task { await data.purgeQuarantinedConversations() }
      }
      Button("Cancel", role: .cancel) {}
    } message: {
      Text("This permanently deletes \(quarantinedCount) unreadable chat file\(quarantinedCount == 1 ? "" : "s") that could not be decoded. Healthy conversations are unaffected.")
    }
    .confirmationDialog(
      "Delete all conversations?",
      isPresented: $confirmDeleteConversations,
      titleVisibility: .visible
    ) {
      Button("Delete All Conversations", role: .destructive) {
        Task { await data.deleteAllConversations() }
      }
      Button("Cancel", role: .cancel) {}
    } message: {
      Text("Projects, provider connections, Library items, and credentials remain. Conversation history cannot be recovered unless it exists in a backup.")
    }
    .confirmationDialog(
      "Reset all BYOK Chat data?",
      isPresented: $confirmResetApplication,
      titleVisibility: .visible
    ) {
      Button("Reset and Keep Workspace Backup", role: .destructive) {
        Task { await data.resetApplicationDataKeepingBackup() }
      }
      Button("Cancel", role: .cancel) {}
    } message: {
      Text("The current workspace is moved to a recovery folder before reset. Provider/MCP credentials and telemetry are then deleted and cannot be recovered from that folder.")
    }
    .alert(
      "Data Operation Failed",
      isPresented: Binding(
        get: { data.errorMessage != nil },
        set: { if !$0 { data.errorMessage = nil } }
      )
    ) {
      Button("OK") { data.errorMessage = nil }
    } message: {
      Text(data.errorMessage ?? "Unknown error")
    }
  }

  private var storageSection: some View {
    MacSettingsCard {
      HStack(alignment: .center, spacing: 12) {
        VStack(alignment: .leading, spacing: 2) {
          Text("Storage")
            .foregroundStyle(theme.textPrimary)
          Text(storageSubtitle)
            .font(.caption)
            .foregroundStyle(theme.textSecondary)
            .monospacedDigit()
        }

        Spacer(minLength: 8)

        if let report {
          Text(formattedBytes(report.totalBytes))
            .font(.system(size: 12, weight: .medium, design: .monospaced))
            .foregroundStyle(theme.textSecondary)
        } else {
          ProgressView()
            .controlSize(.small)
        }
      }

      if let report, report.hasCleanupWarning || quarantinedCount > 0 {
        VStack(alignment: .leading, spacing: 8) {
          if report.isDeviceSpaceLow {
            warningRow(
              icon: "externaldrive.badge.exclamationmark",
              title: "Mac storage is running low",
              detail: "Less than 250 MB is available on this Mac. Clear cache or remove large chats and files to avoid failed saves."
            )
          }
          if report.isStorageLarge {
            warningRow(
              icon: "internaldrive",
              title: "Local data is over 500 MB",
              detail: "Consider clearing cache or removing older conversations and unused Library files."
            )
          }
          if quarantinedCount > 0 {
            warningRow(
              icon: "doc.badge.exclamationmark",
              title: "\(quarantinedCount) corrupted chat \(quarantinedCount == 1 ? "file" : "files") found",
              detail: "Unreadable files were set aside so the rest of your history stays safe."
            )
          }
        }
      }

      MacSettingsDivider()

      HStack(spacing: 8) {
        Text("Cache: \(cacheSizeSummary)")
          .foregroundStyle(theme.textPrimary)
          .monospacedDigit()
        Spacer()
        Button {
          clearCacheWithFeedback()
        } label: {
          HStack(spacing: 4) {
            if didClearCache {
              Image(systemName: "checkmark")
                .font(.system(size: 11, weight: .semibold))
                .foregroundStyle(.green)
              Text("Cleared")
            } else {
              Text("Clear Cache")
            }
          }
          .contentTransition(.opacity)
        }
        .buttonStyle(MacSettingsButtonStyle())
        .disabled(data.isBusy || (!didClearCache && cacheBytes == 0))
        .animation(.easeOut(duration: 0.16), value: didClearCache)
      }

      if quarantinedCount > 0 {
        MacSettingsDivider()

        HStack {
          Text("Corrupted chat files (\(quarantinedCount))")
            .foregroundStyle(theme.textPrimary)
          Spacer()
          Button("Remove…", role: .destructive) {
            confirmPurgeQuarantined = true
          }
          .buttonStyle(MacSettingsButtonStyle(isDestructive: true))
          .disabled(data.isBusy)
        }
      }
    }
  }

  private var backupSection: some View {
    MacSettingsCard {
      HStack(alignment: .center, spacing: 12) {
        VStack(alignment: .leading, spacing: 2) {
          Text("Backup")
            .foregroundStyle(theme.textPrimary)
          Text("Chats, files, projects, providers, and prompts. Credentials are never included.")
            .font(.caption)
            .foregroundStyle(theme.textSecondary)
            .fixedSize(horizontal: false, vertical: true)
        }

        Spacer(minLength: 8)

        HStack(spacing: 6) {
          Button("Export…") {
            exportBackup()
          }
          .buttonStyle(MacSettingsButtonStyle())

          Button("Import…") {
            chooseImport()
          }
          .buttonStyle(MacSettingsButtonStyle())
        }
        .disabled(data.isBusy)
      }

      if app.lastRecoveryBackupURL != nil {
        MacSettingsDivider()

        HStack {
          Text("Recovery backup")
            .foregroundStyle(theme.textPrimary)
          Spacer(minLength: 8)
          Button("Show in Finder") {
            app.revealRecoveryBackup()
          }
          .buttonStyle(MacSettingsButtonStyle())
        }
      }
    }
  }

  private var destructiveActionsSection: some View {
    MacSettingsCard {
      HStack {
        Text("Delete all conversations")
          .foregroundStyle(theme.textPrimary)
        Spacer()
        Button("Delete…", role: .destructive) {
          confirmDeleteConversations = true
        }
        .buttonStyle(MacSettingsButtonStyle(isDestructive: true))
        .disabled(conversationCount == 0)
      }

      MacSettingsDivider()

      HStack {
        Text("Reset app data")
          .foregroundStyle(theme.textPrimary)
        Spacer()
        Button("Reset…", role: .destructive) {
          confirmResetApplication = true
        }
        .buttonStyle(MacSettingsButtonStyle(isDestructive: true))
      }
    }
    .disabled(data.isBusy)
  }

  private func warningRow(icon: String, title: String, detail: String) -> some View {
    HStack(alignment: .top, spacing: 8) {
      Image(systemName: icon)
        .font(.caption.weight(.semibold))
        .foregroundStyle(theme.warning)
        .padding(.top, 2)

      VStack(alignment: .leading, spacing: 2) {
        Text(title)
          .font(.caption.weight(.semibold))
          .foregroundStyle(theme.textPrimary)
        Text(detail)
          .font(.caption)
          .foregroundStyle(theme.textSecondary)
          .fixedSize(horizontal: false, vertical: true)
      }
    }
    .padding(8)
    .frame(maxWidth: .infinity, alignment: .leading)
    .background(
      theme.warning.opacity(0.10),
      in: RoundedRectangle(cornerRadius: 6, style: .continuous)
    )
    .overlay {
      RoundedRectangle(cornerRadius: 6, style: .continuous)
        .strokeBorder(theme.warning.opacity(0.30), lineWidth: 1)
    }
  }

  private func formattedBytes(_ bytes: Int64) -> String {
    ByteCountFormatter.string(fromByteCount: max(0, bytes), countStyle: .file)
  }

  private func clearCacheWithFeedback() {
    guard !data.isBusy else { return }
    Task { @MainActor in
      let cleared = await data.clearCache()
      guard cleared else { return }
      clearCacheFeedbackTask?.cancel()
      withAnimation(.easeOut(duration: 0.16)) {
        didClearCache = true
      }
      clearCacheFeedbackTask = Task { @MainActor in
        try? await Task.sleep(for: .seconds(1.5))
        guard !Task.isCancelled else { return }
        withAnimation(.easeOut(duration: 0.2)) {
          didClearCache = false
        }
      }
    }
  }

  private func exportBackup() {
    Task { @MainActor in
      guard let bytes = await data.makeBackupData() else { return }
      await saveJSON(bytes, suggestedName: "BYOKchat-backup")
    }
  }

  private func saveJSON(_ dataBytes: Data, suggestedName: String) async {
    let panel = NSSavePanel()
    panel.allowedContentTypes = [.json]
    panel.canCreateDirectories = true
    panel.nameFieldStringValue = "\(suggestedName)-\(Self.fileDate).json"
    let response = await presentPanel(panel)
    guard response == .OK, let url = panel.url else { return }
    do {
      try dataBytes.write(to: url, options: .atomic)
      data.statusMessage = "Exported \(url.lastPathComponent)"
    } catch {
      MacAppAnalytics.reportError(
        operation: "data_export_write",
        component: "data",
        error: error
      )
      data.errorMessage = error.localizedDescription
    }
  }

  private func chooseImport() {
    Task { @MainActor in
      let panel = NSOpenPanel()
      panel.allowedContentTypes = [.json]
      panel.allowsMultipleSelection = false
      panel.canChooseFiles = true
      panel.canChooseDirectories = false
      let response = await presentPanel(panel)
      guard response == .OK, let url = panel.url else { return }
      pendingImportURL = url
    }
  }

  private func presentPanel(_ panel: NSSavePanel) async -> NSApplication.ModalResponse {
    if let window = NSApp.keyWindow {
      return await panel.beginSheetModal(for: window)
    }
    return await panel.begin()
  }

  private func runPendingImport(strategy: ProviderImportStrategy) {
    guard let url = pendingImportURL else { return }
    pendingImportURL = nil
    Task { @MainActor in
      await data.importBackup(from: url, strategy: strategy)
    }
  }

  private static var fileDate: String {
    let formatter = DateFormatter()
    formatter.dateFormat = "yyyy-MM-dd-HHmmss"
    return formatter.string(from: .now)
  }
}
