import AppKit
import BYOKchatProviderCore
import MacAppFoundation
import SwiftUI
import UniformTypeIdentifiers

struct MacBackupExportWizardSheet: View {
  @Bindable var data: MacDataManagementModel

  @Environment(\.macAppTheme) private var theme
  @Environment(\.dismiss) private var dismiss

  private enum Step {
    case loading
    case configure(BYOKBackupExportPreview)
    case exporting
    case completed(filename: String, manifest: BYOKBackupManifest)
  }

  @State private var step: Step = .loading
  @State private var selection = BYOKBackupSelection()
  @State private var localError: String?

  var body: some View {
    VStack(spacing: 0) {
      header

      Divider().opacity(0.5)

      Group {
        switch step {
        case .loading:
          loadingView
        case .configure(let preview):
          configureView(preview: preview)
        case .exporting:
          progressView
        case .completed(let filename, let manifest):
          completedView(filename: filename, manifest: manifest)
        }
      }
      .frame(maxWidth: .infinity, maxHeight: .infinity)

      Divider().opacity(0.5)

      footer
    }
    .frame(width: 480, height: 500)
    .background(theme.canvas)
    .task {
      let preview = await data.loadExportPreview()
      selection = .allAvailable(for: preview.availability)
      step = .configure(preview)
    }
    .alert(
      "Export Failed",
      isPresented: Binding(
        get: { localError != nil },
        set: { if !$0 { localError = nil } }
      )
    ) {
      Button("OK") { localError = nil }
    } message: {
      Text(localError ?? "Unknown error")
    }
  }

  private var header: some View {
    HStack {
      VStack(alignment: .leading, spacing: 2) {
        Text("Export Backup")
          .font(.headline)
          .foregroundStyle(theme.textPrimary)
        Text("Create a portable .byokchat archive for iOS or macOS.")
          .font(.caption)
          .foregroundStyle(theme.textSecondary)
      }
      Spacer()
    }
    .padding(.horizontal, 16)
    .padding(.vertical, 12)
  }

  private var loadingView: some View {
    VStack(spacing: 10) {
      ProgressView()
      Text("Inspecting local data…")
        .font(.caption)
        .foregroundStyle(theme.textSecondary)
    }
  }

  private func configureView(preview: BYOKBackupExportPreview) -> some View {
    let availability = preview.availability
    return ScrollView {
      VStack(alignment: .leading, spacing: 12) {
        MacSettingsCard("Include in Backup") {
          ForEach(Array(BYOKBackupCategory.allCases.enumerated()), id: \.element.id) { index, category in
            if index > 0 {
              MacSettingsDivider()
            }
            categoryRow(
              category: category,
              availability: availability,
              requireProvidersForChats: true
            )
          }
        }

        MacSettingsCard {
          HStack {
            Text("Estimated size")
              .foregroundStyle(theme.textPrimary)
            Spacer()
            Text(
              ByteCountFormatter.string(
                fromByteCount: max(0, availability.estimatedBytes(for: selection)),
                countStyle: .file
              )
            )
            .font(.system(size: 12, weight: .medium, design: .monospaced))
            .foregroundStyle(theme.textSecondary)
          }
          Text("Unavailable categories are disabled. API keys and MCP credentials stay in Keychain and are never exported.")
            .font(.caption)
            .foregroundStyle(theme.textSecondary)
            .fixedSize(horizontal: false, vertical: true)
        }
      }
      .padding(16)
    }
  }

  private var progressView: some View {
    VStack(spacing: 12) {
      if let progress = data.progress, progress.totalUnits > 1 {
        ProgressView(value: progress.fractionCompleted)
          .frame(width: 260)
      } else {
        ProgressView()
      }
      Text(data.progress?.message ?? "Creating backup archive…")
        .font(.caption)
        .foregroundStyle(theme.textSecondary)
    }
    .padding(24)
  }

  private func completedView(filename: String, manifest: BYOKBackupManifest) -> some View {
    ScrollView {
      VStack(alignment: .leading, spacing: 12) {
        MacSettingsCard {
          HStack(spacing: 10) {
            Image(systemName: "checkmark.circle.fill")
              .font(.title2)
              .foregroundStyle(.green)
            VStack(alignment: .leading, spacing: 2) {
              Text("Backup Exported")
                .font(.headline)
                .foregroundStyle(theme.textPrimary)
              Text(filename)
                .font(.caption)
                .foregroundStyle(theme.textSecondary)
            }
          }
        }

        MacSettingsCard("Included") {
          if let bytes = manifest.archiveFileBytes {
            HStack {
              Text("Archive size")
                .foregroundStyle(theme.textPrimary)
              Spacer()
              Text(ByteCountFormatter.string(fromByteCount: bytes, countStyle: .file))
                .font(.system(size: 12, design: .monospaced))
                .foregroundStyle(theme.textSecondary)
            }
          }
          ForEach(BYOKBackupCategory.allCases.filter { manifest.availability.isAvailable($0) }) { category in
            MacSettingsDivider()
            HStack {
              Text(category.title)
                .foregroundStyle(theme.textPrimary)
              Spacer()
              Text(manifest.availability.detailSummary(for: category))
                .font(.caption)
                .foregroundStyle(theme.textSecondary)
            }
          }
        }
      }
      .padding(16)
    }
  }

  private var footer: some View {
    HStack {
      switch step {
      case .completed:
        Spacer()
        Button("Done") { dismiss() }
          .keyboardShortcut(.defaultAction)
          .buttonStyle(.borderedProminent)
      case .exporting:
        Spacer()
        Button("Working…") {}
          .disabled(true)
          .buttonStyle(MacSettingsButtonStyle())
      case .loading:
        Button("Cancel") { dismiss() }
          .buttonStyle(MacSettingsButtonStyle())
        Spacer()
      case .configure:
        Button("Cancel") { dismiss() }
          .buttonStyle(MacSettingsButtonStyle())
        Spacer()
        Button("Choose Location & Export…") {
          chooseDestinationAndExport()
        }
        .keyboardShortcut(.defaultAction)
        .buttonStyle(.borderedProminent)
        .disabled(!selection.hasAnySelected || data.isBusy)
      }
    }
    .padding(.horizontal, 16)
    .padding(.vertical, 12)
  }

  private func categoryRow(
    category: BYOKBackupCategory,
    availability: BYOKBackupAvailability,
    requireProvidersForChats: Bool
  ) -> some View {
    let isDisabled = selection.isToggleDisabled(
      category,
      availability: availability,
      requireProvidersForChats: requireProvidersForChats
    )
    let isLockedForChats =
      category == .providers && requireProvidersForChats && selection.includeChats
      && availability.isAvailable(.providers)
    let subtitle = isLockedForChats
      ? "\(availability.detailSummary(for: category)) · Required for chats"
      : availability.detailSummary(for: category, selection: selection)

    return HStack(spacing: 10) {
      Image(systemName: category.systemImage)
        .frame(width: 16)
        .foregroundStyle(isDisabled ? theme.textSecondary.opacity(0.6) : theme.textSecondary)
      VStack(alignment: .leading, spacing: 1) {
        Text(category.title)
          .foregroundStyle(isDisabled ? theme.textSecondary : theme.textPrimary)
        Text(subtitle)
          .font(.caption)
          .foregroundStyle(theme.textSecondary)
      }
      Spacer()
      Toggle(
        "",
        isOn: Binding(
          get: { selection.isSelected(category) },
          set: { newValue in
            selection.setSelected(
              newValue,
              for: category,
              availability: availability,
              requireProvidersForChats: requireProvidersForChats
            )
          }
        )
      )
      .labelsHidden()
      .toggleStyle(.switch)
      .controlSize(.small)
      .disabled(isDisabled)
    }
  }

  private func chooseDestinationAndExport() {
    let previousStep = step
    Task { @MainActor in
      let panel = NSSavePanel()
      panel.allowedContentTypes = [.byokBackupArchive]
      panel.canCreateDirectories = true
      panel.nameFieldStringValue = BYOKBackupPolicy.suggestedFilename()
      let response: NSApplication.ModalResponse
      if let window = NSApp.keyWindow {
        response = await panel.beginSheetModal(for: window)
      } else {
        response = await panel.begin()
      }
      guard response == .OK, let destinationURL = panel.url else { return }

      step = .exporting
      if let manifest = await data.exportBackupArchive(to: destinationURL, selection: selection) {
        step = .completed(filename: destinationURL.lastPathComponent, manifest: manifest)
      } else {
        localError = data.errorMessage ?? "Backup export failed."
        data.errorMessage = nil
        step = previousStep
      }
    }
  }
}

struct MacBackupRestoreWizardSheet: View {
  let archiveURL: URL
  let app: MacAppModel
  @Bindable var data: MacDataManagementModel

  @Environment(\.macAppTheme) private var theme
  @Environment(\.dismiss) private var dismiss

  private enum Step {
    case loading
    case failed(String)
    case configure(MacBackupArchiveInspection)
    case restoring
    case completed(BYOKchatImportSummary, cleanupWarning: String?)
  }

  @State private var step: Step = .loading
  @State private var strategy: ProviderImportStrategy = .keepExisting
  @State private var selection = BYOKBackupSelection()
  @State private var confirmReplace = false
  @State private var localError: String?

  var body: some View {
    VStack(spacing: 0) {
      header

      Divider().opacity(0.5)

      Group {
        switch step {
        case .loading:
          loadingView
        case .failed(let message):
          failedView(message: message)
        case .configure(let inspection):
          configureView(inspection: inspection)
        case .restoring:
          progressView
        case .completed(let summary, let cleanupWarning):
          completedView(summary: summary, cleanupWarning: cleanupWarning)
        }
      }
      .frame(maxWidth: .infinity, maxHeight: .infinity)

      Divider().opacity(0.5)

      footer
    }
    .frame(width: 500, height: 560)
    .background(theme.canvas)
    .task {
      await loadManifest()
    }
    .onDisappear {
      BYOKBackupPolicy.cleanupStagedArchive(at: archiveURL)
    }
    .confirmationDialog(
      "Replace selected local data?",
      isPresented: $confirmReplace,
      titleVisibility: .visible
    ) {
      Button("Replace Selected Data", role: .destructive) {
        startRestore()
      }
      Button("Cancel", role: .cancel) {}
    } message: {
      Text("Existing local data in the selected categories will be overwritten by this backup. Unselected categories remain untouched.")
    }
    .alert(
      "Restore Failed",
      isPresented: Binding(
        get: { localError != nil },
        set: { if !$0 { localError = nil } }
      )
    ) {
      Button("OK") { localError = nil }
    } message: {
      Text(localError ?? "Unknown error")
    }
  }

  private var header: some View {
    HStack {
      VStack(alignment: .leading, spacing: 2) {
        Text("Restore Backup")
          .font(.headline)
          .foregroundStyle(theme.textPrimary)
        Text(archiveURL.lastPathComponent)
          .font(.caption)
          .foregroundStyle(theme.textSecondary)
          .lineLimit(1)
          .truncationMode(.middle)
      }
      Spacer()
    }
    .padding(.horizontal, 16)
    .padding(.vertical, 12)
  }

  private var loadingView: some View {
    VStack(spacing: 10) {
      ProgressView()
      Text("Reading backup manifest…")
        .font(.caption)
        .foregroundStyle(theme.textSecondary)
    }
  }

  private func failedView(message: String) -> some View {
    VStack(spacing: 10) {
      Image(systemName: "exclamationmark.triangle")
        .font(.title)
        .foregroundStyle(theme.warning)
      Text("Couldn't Read Backup")
        .font(.headline)
        .foregroundStyle(theme.textPrimary)
      Text(message)
        .font(.caption)
        .foregroundStyle(theme.textSecondary)
        .multilineTextAlignment(.center)
        .frame(maxWidth: 360)
    }
    .padding(24)
  }

  private func configureView(inspection: MacBackupArchiveInspection) -> some View {
    let manifest = inspection.manifest
    let availability = manifest.availability
    let requireProviders = inspection.requiresProvidersForChats(strategy: strategy)

    return ScrollView {
      VStack(alignment: .leading, spacing: 12) {
        MacSettingsCard("Backup Details") {
          HStack {
            Text("Exported")
              .foregroundStyle(theme.textPrimary)
            Spacer()
            Text(manifest.exportedAt.formatted(date: .abbreviated, time: .shortened))
              .font(.caption)
              .foregroundStyle(theme.textSecondary)
          }
          MacSettingsDivider()
          HStack {
            Text("Source")
              .foregroundStyle(theme.textPrimary)
            Spacer()
            let versionSuffix = manifest.appVersion.isEmpty ? "" : " · v\(manifest.appVersion)"
            Text("\(manifest.sourcePlatform.displayName)\(versionSuffix)")
              .font(.caption)
              .foregroundStyle(theme.textSecondary)
          }
          if let bytes = manifest.archiveFileBytes {
            MacSettingsDivider()
            HStack {
              Text("Size")
                .foregroundStyle(theme.textPrimary)
              Spacer()
              Text(ByteCountFormatter.string(fromByteCount: bytes, countStyle: .file))
                .font(.system(size: 12, design: .monospaced))
                .foregroundStyle(theme.textSecondary)
            }
          }
        }

        MacSettingsCard("Restore Mode") {
          Picker("Restore Mode", selection: $strategy) {
            Text("Merge with Existing").tag(ProviderImportStrategy.keepExisting)
            Text("Replace Existing").tag(ProviderImportStrategy.replaceExisting)
          }
          .pickerStyle(.segmented)
          .labelsHidden()
          .onChange(of: strategy) { _, newStrategy in
            selection.normalize(
              for: availability,
              requireProvidersForChats: inspection.requiresProvidersForChats(strategy: newStrategy)
            )
          }

          Text(
            strategy == .keepExisting
              ? "Merge keeps existing local data where possible and adds missing items from the backup."
              : "Replace overwrites only the selected categories below. Unselected categories stay untouched."
          )
          .font(.caption)
          .foregroundStyle(theme.textSecondary)
          .fixedSize(horizontal: false, vertical: true)
        }

        MacSettingsCard("Categories to Restore") {
          ForEach(Array(BYOKBackupCategory.allCases.enumerated()), id: \.element.id) { index, category in
            if index > 0 {
              MacSettingsDivider()
            }
            let isDisabled = selection.isToggleDisabled(
              category,
              availability: availability,
              requireProvidersForChats: requireProviders
            )
            let isLockedForChats =
              category == .providers && requireProviders && selection.includeChats
              && availability.isAvailable(.providers)
            let subtitle = isLockedForChats
              ? "\(availability.detailSummary(for: category)) · Required for chats"
              : availability.detailSummary(for: category, selection: selection)

            HStack(spacing: 10) {
              Image(systemName: category.systemImage)
                .frame(width: 16)
                .foregroundStyle(isDisabled ? theme.textSecondary.opacity(0.6) : theme.textSecondary)
              VStack(alignment: .leading, spacing: 1) {
                Text(category.title)
                  .foregroundStyle(isDisabled ? theme.textSecondary : theme.textPrimary)
                Text(subtitle)
                  .font(.caption)
                  .foregroundStyle(theme.textSecondary)
              }
              Spacer()
              Toggle(
                "",
                isOn: Binding(
                  get: { selection.isSelected(category) },
                  set: { newValue in
                    selection.setSelected(
                      newValue,
                      for: category,
                      availability: availability,
                      requireProvidersForChats: requireProviders
                    )
                  }
                )
              )
              .labelsHidden()
              .toggleStyle(.switch)
              .controlSize(.small)
              .disabled(isDisabled)
            }
          }

          MacSettingsDivider()
          Text("Categories not present in this backup are disabled. API keys and MCP credentials are never imported.")
            .font(.caption)
            .foregroundStyle(theme.textSecondary)
            .fixedSize(horizontal: false, vertical: true)
        }
      }
      .padding(16)
    }
  }

  private var progressView: some View {
    VStack(spacing: 12) {
      if let progress = data.progress, progress.totalUnits > 1 {
        ProgressView(value: progress.fractionCompleted)
          .frame(width: 260)
      } else {
        ProgressView()
      }
      Text(data.progress?.message ?? "Restoring backup…")
        .font(.caption)
        .foregroundStyle(theme.textSecondary)
    }
    .padding(24)
  }

  private func completedView(
    summary: BYOKchatImportSummary,
    cleanupWarning: String?
  ) -> some View {
    ScrollView {
      VStack(alignment: .leading, spacing: 12) {
        MacSettingsCard {
          HStack(spacing: 10) {
            Image(systemName: "checkmark.circle.fill")
              .font(.title2)
              .foregroundStyle(.green)
            VStack(alignment: .leading, spacing: 2) {
              Text("Backup Restored")
                .font(.headline)
                .foregroundStyle(theme.textPrimary)
              Text("Selected data has been restored to this Mac.")
                .font(.caption)
                .foregroundStyle(theme.textSecondary)
            }
          }
        }

        MacSettingsCard("Restored Summary") {
          summaryRows(summary)
        }

        if !summary.importedAccountLabels.isEmpty || !summary.importedMCPServerNames.isEmpty {
          MacSettingsCard("Re-enter Credentials") {
            ForEach(summary.importedAccountLabels, id: \.self) { label in
              Label(label, systemImage: "key.horizontal")
                .foregroundStyle(theme.textPrimary)
            }
            ForEach(summary.importedMCPServerNames, id: \.self) { name in
              Label(name, systemImage: "shippingbox")
                .foregroundStyle(theme.textPrimary)
            }
            MacSettingsDivider()
            Text("API keys and MCP tokens are never included in backups. Re-enter credentials in Connections or MCP Servers before chatting.")
              .font(.caption)
              .foregroundStyle(theme.textSecondary)
              .fixedSize(horizontal: false, vertical: true)
            if !summary.importedAccountLabels.isEmpty {
              Button("Open Connections") {
                app.requestOpenProvidersInMainWindow()
                dismiss()
              }
              .buttonStyle(MacSettingsButtonStyle())
            }
          }
        }

        if !summary.warnings.isEmpty || cleanupWarning != nil {
          MacSettingsCard("Attention") {
            ForEach(Array(summary.warnings.enumerated()), id: \.offset) { index, warning in
              if index > 0 {
                MacSettingsDivider()
              }
              HStack(alignment: .top, spacing: 6) {
                Image(systemName: "exclamationmark.triangle.fill")
                  .font(.caption)
                  .foregroundStyle(theme.warning)
                Text(warning)
                  .font(.caption)
                  .foregroundStyle(theme.warning)
                  .fixedSize(horizontal: false, vertical: true)
              }
            }
            if let cleanupWarning {
              if !summary.warnings.isEmpty {
                MacSettingsDivider()
              }
              Text(cleanupWarning)
                .font(.caption)
                .foregroundStyle(theme.warning)
                .fixedSize(horizontal: false, vertical: true)
            }
          }
        }
      }
      .padding(16)
    }
  }

  @ViewBuilder
  private func summaryRows(_ summary: BYOKchatImportSummary) -> some View {
    let items: [(String, String)] = [
      summary.accountCount > 0 ? ("Connections", "\(summary.accountCount)") : nil,
      summary.conversationCount > 0 ? ("Chats", "\(summary.conversationCount)") : nil,
      summary.restoredAttachmentCount > 0 ? ("Attachments", "\(summary.restoredAttachmentCount)") : nil,
      summary.projectCount > 0 ? ("Projects", "\(summary.projectCount)") : nil,
      summary.libraryEntryCount > 0 ? ("Library files", "\(summary.libraryEntryCount)") : nil,
      summary.mcpServerCount > 0 ? ("MCP servers", "\(summary.mcpServerCount)") : nil,
      summary.restoredPrompts
        ? (
          "Prompts",
          summary.globalPromptPresets.isEmpty
            ? "Default prompt"
            : "\(summary.globalPromptPresets.count) saved"
        )
        : nil,
    ].compactMap { $0 }

    if items.isEmpty {
      Text("No new items needed to be added.")
        .font(.caption)
        .foregroundStyle(theme.textSecondary)
    } else {
      ForEach(Array(items.enumerated()), id: \.offset) { index, item in
        if index > 0 {
          MacSettingsDivider()
        }
        HStack {
          Text(item.0)
            .foregroundStyle(theme.textPrimary)
          Spacer()
          Text(item.1)
            .font(.caption)
            .foregroundStyle(theme.textSecondary)
        }
      }
    }
  }

  private var footer: some View {
    HStack {
      switch step {
      case .completed:
        Spacer()
        Button("Done") { dismiss() }
          .keyboardShortcut(.defaultAction)
          .buttonStyle(.borderedProminent)
      case .failed:
        Spacer()
        Button("Close") { dismiss() }
          .keyboardShortcut(.defaultAction)
          .buttonStyle(MacSettingsButtonStyle())
      case .restoring:
        Spacer()
        Button("Restoring…") {}
          .disabled(true)
          .buttonStyle(MacSettingsButtonStyle())
      case .loading:
        Button("Cancel") { dismiss() }
          .buttonStyle(MacSettingsButtonStyle())
        Spacer()
      case .configure:
        Button("Cancel") { dismiss() }
          .buttonStyle(MacSettingsButtonStyle())
        Spacer()
        Button(
          strategy == .replaceExisting ? "Replace Selected Data" : "Restore Backup",
          role: strategy == .replaceExisting ? .destructive : nil
        ) {
          if strategy == .replaceExisting,
            data.hasLocalDataAffectedByReplace(selection: selection)
          {
            confirmReplace = true
          } else {
            startRestore()
          }
        }
        .keyboardShortcut(.defaultAction)
        .buttonStyle(.borderedProminent)
        .disabled(!selection.hasAnySelected || data.isBusy)
      }
    }
    .padding(.horizontal, 16)
    .padding(.vertical, 12)
  }

  private func loadManifest() async {
    do {
      let inspection = try await data.inspectBackupArchive(at: archiveURL)
      var initial = BYOKBackupSelection.allAvailable(for: inspection.manifest.availability)
      initial.normalize(
        for: inspection.manifest.availability,
        requireProvidersForChats: inspection.requiresProvidersForChats(strategy: strategy)
      )
      selection = initial
      step = .configure(inspection)
    } catch {
      step = .failed(error.localizedDescription)
    }
  }

  private func startRestore() {
    let previousStep = step
    step = .restoring
    Task { @MainActor in
      let summary = await data.importBackupArchive(
        from: archiveURL,
        strategy: strategy,
        selection: selection
      )
      if let summary {
        let warning = data.errorMessage
        data.errorMessage = nil
        data.statusMessage = nil
        step = .completed(summary, cleanupWarning: warning)
      } else {
        localError = data.errorMessage ?? "Backup restore failed."
        data.errorMessage = nil
        step = previousStep
      }
    }
  }
}
