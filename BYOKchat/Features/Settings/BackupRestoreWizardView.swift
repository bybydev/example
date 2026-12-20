import AppFoundation
import BYOKchatProviderCore
import SwiftUI
import UniformTypeIdentifiers

struct BackupExportWizardSheet: View {
  @Bindable var dataPortability: DataPortabilityModel
  var onExported: (String) -> Void = { _ in }

  @Environment(\.appFoundationTheme) private var theme
  @Environment(\.dismiss) private var dismiss

  private enum Step {
    case loading
    case configure(BYOKBackupExportPreview)
    case exporting
    case completed(filename: String, manifest: BYOKBackupManifest)
  }

  @State private var step: Step = .loading
  @State private var selection = BYOKBackupSelection()
  @State private var exportDocument: BackupArchiveDocument?
  @State private var exportFilename = BYOKBackupPolicy.suggestedFilename()
  @State private var pendingTempURL: URL?
  @State private var pendingManifest: BYOKBackupManifest?
  @State private var showExporter = false
  @State private var localError: String?

  var body: some View {
    NavigationStack {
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
      .navigationTitle("Export Backup")
      .navigationBarTitleDisplayMode(.inline)
      .toolbar {
        ToolbarItem(placement: .topBarLeading) {
          if case .completed = step {
            EmptyView()
          } else {
            Button("Cancel") {
              cleanupPendingTempFile()
              dismiss()
            }
            .disabled(dataPortability.isBusy)
          }
        }
      }
    }
    .interactiveDismissDisabled(dataPortability.isBusy)
    .task {
      let preview = await dataPortability.loadExportPreview()
      selection = .allAvailable(for: preview.availability)
      step = .configure(preview)
    }
    .onDisappear {
      cleanupPendingTempFile()
    }
    .fileExporter(
      isPresented: $showExporter,
      document: exportDocument,
      contentType: .byokBackupArchive,
      defaultFilename: exportFilename
    ) { result in
      exportDocument = nil
      let manifest = pendingManifest
      pendingManifest = nil
      cleanupPendingTempFile()
      switch result {
      case .success(let url):
        let name = url.lastPathComponent
        onExported(name)
        if let manifest {
          step = .completed(filename: name, manifest: manifest)
        } else {
          dismiss()
        }
      case .failure(let error):
        if (error as? CocoaError)?.code != .userCancelled {
          BYOKAppAnalytics.reportError(
            operation: "data_export_write",
            component: "data",
            error: error
          )
          localError = error.localizedDescription
        }
        Task { @MainActor in
          let preview = await dataPortability.loadExportPreview()
          step = .configure(preview)
        }
      }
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

  private var loadingView: some View {
    VStack(spacing: 12) {
      ProgressView()
      Text("Inspecting local data…")
        .font(.subheadline)
        .foregroundStyle(theme.secondaryForegroundColor)
    }
    .frame(maxWidth: .infinity, maxHeight: .infinity)
    .background(AppThemeBackground(theme: theme))
  }

  private func configureView(preview: BYOKBackupExportPreview) -> some View {
    let availability = preview.availability
    return Form {
      Section {
        ForEach(BYOKBackupCategory.allCases) { category in
          categoryToggleRow(
            category: category,
            availability: availability,
            requireProvidersForChats: true
          )
        }
      } header: {
        Text("Include in Backup")
      } footer: {
        Text("Unavailable categories are disabled. API keys and MCP credentials are stored in Keychain and are never exported.")
          .foregroundStyle(theme.secondaryForegroundColor)
      }
      .listRowBackground(theme.surfaceColor)

      Section {
        LabeledContent("Format") {
          Text(".byokchat archive")
            .foregroundStyle(theme.secondaryForegroundColor)
        }
        LabeledContent("Estimated Size") {
          Text(
            ByteCountFormatter.string(
              fromByteCount: max(0, availability.estimatedBytes(for: selection)),
              countStyle: .file
            )
          )
          .monospacedDigit()
          .foregroundStyle(theme.secondaryForegroundColor)
        }
      }
      .listRowBackground(theme.surfaceColor)

      Section {
        Button {
          startExport()
        } label: {
          Text("Create Backup…")
            .fontWeight(.semibold)
            .frame(maxWidth: .infinity)
        }
        .disabled(!selection.hasAnySelected || dataPortability.isBusy)
      }
      .listRowBackground(theme.surfaceColor)
    }
    .scrollContentBackground(.hidden)
    .foregroundStyle(theme.primaryForegroundColor)
    .background(AppThemeBackground(theme: theme))
  }

  private var progressView: some View {
    VStack(spacing: 16) {
      if let progress = dataPortability.progress, progress.totalUnits > 1 {
        ProgressView(value: progress.fractionCompleted)
          .frame(maxWidth: 260)
      } else {
        ProgressView()
      }
      Text(dataPortability.progress?.message ?? "Creating backup…")
        .font(.subheadline)
        .foregroundStyle(theme.secondaryForegroundColor)
    }
    .padding(24)
    .frame(maxWidth: .infinity, maxHeight: .infinity)
    .background(AppThemeBackground(theme: theme))
  }

  private func completedView(filename: String, manifest: BYOKBackupManifest) -> some View {
    Form {
      Section {
        VStack(spacing: 10) {
          Image(systemName: "checkmark.circle.fill")
            .font(.system(size: 40))
            .foregroundStyle(.green)
          Text("Backup Exported")
            .font(.headline)
          Text(filename)
            .font(.caption)
            .foregroundStyle(theme.secondaryForegroundColor)
            .multilineTextAlignment(.center)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 8)
      }
      .listRowBackground(theme.surfaceColor)

      Section("Included") {
        if let bytes = manifest.archiveFileBytes {
          LabeledContent("Archive Size") {
            Text(ByteCountFormatter.string(fromByteCount: bytes, countStyle: .file))
              .foregroundStyle(theme.secondaryForegroundColor)
          }
        }
        ForEach(BYOKBackupCategory.allCases.filter { manifest.availability.isAvailable($0) }) { category in
          LabeledContent(category.title) {
            Text(manifest.availability.detailSummary(for: category))
              .foregroundStyle(theme.secondaryForegroundColor)
          }
        }
      }
      .listRowBackground(theme.surfaceColor)

      Section {
        Button {
          dismiss()
        } label: {
          Text("Done")
            .fontWeight(.semibold)
            .frame(maxWidth: .infinity)
        }
      }
      .listRowBackground(theme.surfaceColor)
    }
    .scrollContentBackground(.hidden)
    .foregroundStyle(theme.primaryForegroundColor)
    .background(AppThemeBackground(theme: theme))
  }

  private func categoryToggleRow(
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

    return Toggle(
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
    ) {
      Label {
        VStack(alignment: .leading, spacing: 2) {
          Text(category.title)
          Text(subtitle)
            .font(.caption)
            .foregroundStyle(theme.secondaryForegroundColor)
        }
      } icon: {
        Image(systemName: category.systemImage)
      }
    }
    .disabled(isDisabled)
  }

  private func startExport() {
    step = .exporting
    Task { @MainActor in
      guard let result = await dataPortability.exportBackupArchive(selection: selection) else {
        localError = dataPortability.errorMessage ?? "Backup export failed."
        dataPortability.errorMessage = nil
        let preview = await dataPortability.loadExportPreview()
        step = .configure(preview)
        return
      }
      cleanupPendingTempFile()
      pendingTempURL = result.tempURL
      pendingManifest = result.manifest
      exportDocument = result.document
      exportFilename = BYOKBackupPolicy.suggestedFilename()
      showExporter = true
    }
  }

  private func cleanupPendingTempFile() {
    if let pendingTempURL {
      try? FileManager.default.removeItem(at: pendingTempURL)
      self.pendingTempURL = nil
    }
  }
}

struct BackupRestoreWizardSheet: View {
  let archiveURL: URL
  @Bindable var dataPortability: DataPortabilityModel

  @Environment(\.appFoundationTheme) private var theme
  @Environment(\.dismiss) private var dismiss

  private enum Step {
    case loading
    case failed(String)
    case configure(BackupArchiveInspection)
    case restoring
    case completed(BYOKchatImportSummary, cleanupWarning: String?)
  }

  @State private var step: Step = .loading
  @State private var strategy: ProviderImportStrategy = .keepExisting
  @State private var selection = BYOKBackupSelection()
  @State private var confirmReplace = false
  @State private var localError: String?

  var body: some View {
    NavigationStack {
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
      .navigationTitle("Restore Backup")
      .navigationBarTitleDisplayMode(.inline)
      .toolbar {
        ToolbarItem(placement: .topBarLeading) {
          if case .completed = step {
            EmptyView()
          } else {
            Button("Cancel") {
              dismiss()
            }
            .disabled(dataPortability.isBusy)
          }
        }
      }
    }
    .interactiveDismissDisabled(dataPortability.isBusy)
    .task {
      await loadManifest()
    }
    .onDisappear {
      BYOKBackupPolicy.cleanupStagedArchive(at: archiveURL)
    }
    .alert("Replace selected local data?", isPresented: $confirmReplace) {
      Button("Cancel", role: .cancel) {}
      Button("Replace", role: .destructive) {
        startRestore()
      }
    } message: {
      Text(
        "Existing local data in the selected categories will be overwritten by this backup. Unselected categories remain untouched."
      )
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

  private var loadingView: some View {
    VStack(spacing: 12) {
      ProgressView()
      Text("Reading backup manifest…")
        .font(.subheadline)
        .foregroundStyle(theme.secondaryForegroundColor)
    }
    .frame(maxWidth: .infinity, maxHeight: .infinity)
    .background(AppThemeBackground(theme: theme))
  }

  private func failedView(message: String) -> some View {
    ContentUnavailableView {
      Label("Couldn't Read Backup", systemImage: "exclamationmark.triangle")
    } description: {
      Text(message)
    } actions: {
      Button("Close") { dismiss() }
    }
    .frame(maxWidth: .infinity, maxHeight: .infinity)
    .background(AppThemeBackground(theme: theme))
  }

  private func configureView(inspection: BackupArchiveInspection) -> some View {
    let manifest = inspection.manifest
    let availability = manifest.availability
    let requireProviders = inspection.requiresProvidersForChats(strategy: strategy)

    return Form {
      Section("Backup Details") {
        LabeledContent("File") {
          Text(archiveURL.lastPathComponent)
            .lineLimit(1)
            .truncationMode(.middle)
            .foregroundStyle(theme.secondaryForegroundColor)
        }
        LabeledContent("Exported") {
          Text(manifest.exportedAt.formatted(date: .abbreviated, time: .shortened))
            .foregroundStyle(theme.secondaryForegroundColor)
        }
        LabeledContent("Source") {
          let versionSuffix = manifest.appVersion.isEmpty ? "" : " · v\(manifest.appVersion)"
          Text("\(manifest.sourcePlatform.displayName)\(versionSuffix)")
            .foregroundStyle(theme.secondaryForegroundColor)
        }
        if let bytes = manifest.archiveFileBytes {
          LabeledContent("Size") {
            Text(ByteCountFormatter.string(fromByteCount: bytes, countStyle: .file))
              .monospacedDigit()
              .foregroundStyle(theme.secondaryForegroundColor)
          }
        }
      }
      .listRowBackground(theme.surfaceColor)

      Section {
        Picker("Restore Mode", selection: $strategy) {
          Text("Merge").tag(ProviderImportStrategy.keepExisting)
          Text("Replace").tag(ProviderImportStrategy.replaceExisting)
        }
        .pickerStyle(.segmented)
        .onChange(of: strategy) { _, newStrategy in
          selection.normalize(
            for: availability,
            requireProvidersForChats: inspection.requiresProvidersForChats(strategy: newStrategy)
          )
        }
      } header: {
        Text("Restore Mode")
      } footer: {
        Text(
          strategy == .keepExisting
            ? "Merge keeps existing local data where possible and adds missing items from the backup."
            : "Replace overwrites only the selected categories below. Unselected categories stay untouched."
        )
        .foregroundStyle(theme.secondaryForegroundColor)
      }
      .listRowBackground(theme.surfaceColor)

      Section {
        ForEach(BYOKBackupCategory.allCases) { category in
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

          Toggle(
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
          ) {
            Label {
              VStack(alignment: .leading, spacing: 2) {
                Text(category.title)
                Text(subtitle)
                  .font(.caption)
                  .foregroundStyle(theme.secondaryForegroundColor)
              }
            } icon: {
              Image(systemName: category.systemImage)
            }
          }
          .disabled(isDisabled)
        }
      } header: {
        Text("Categories to Restore")
      } footer: {
        Text("Categories not present in this backup are disabled. API keys and MCP credentials are never imported.")
          .foregroundStyle(theme.secondaryForegroundColor)
      }
      .listRowBackground(theme.surfaceColor)

      Section {
        Button(role: strategy == .replaceExisting ? .destructive : nil) {
          if strategy == .replaceExisting,
            dataPortability.hasLocalDataAffectedByReplace(selection: selection)
          {
            confirmReplace = true
          } else {
            startRestore()
          }
        } label: {
          Text(strategy == .replaceExisting ? "Replace Selected Data" : "Restore Backup")
            .fontWeight(.semibold)
            .frame(maxWidth: .infinity)
        }
        .disabled(!selection.hasAnySelected || dataPortability.isBusy)
      }
      .listRowBackground(theme.surfaceColor)
    }
    .scrollContentBackground(.hidden)
    .foregroundStyle(theme.primaryForegroundColor)
    .background(AppThemeBackground(theme: theme))
  }

  private var progressView: some View {
    VStack(spacing: 16) {
      if let progress = dataPortability.progress, progress.totalUnits > 1 {
        ProgressView(value: progress.fractionCompleted)
          .frame(maxWidth: 260)
      } else {
        ProgressView()
      }
      Text(dataPortability.progress?.message ?? "Restoring backup…")
        .font(.subheadline)
        .foregroundStyle(theme.secondaryForegroundColor)
    }
    .padding(24)
    .frame(maxWidth: .infinity, maxHeight: .infinity)
    .background(AppThemeBackground(theme: theme))
  }

  private func completedView(
    summary: BYOKchatImportSummary,
    cleanupWarning: String?
  ) -> some View {
    Form {
      Section {
        VStack(spacing: 10) {
          Image(systemName: "checkmark.circle.fill")
            .font(.system(size: 40))
            .foregroundStyle(.green)
          Text("Backup Restored")
            .font(.headline)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 8)
      }
      .listRowBackground(theme.surfaceColor)

      Section("Restored") {
        let hasRestoredItems =
          summary.accountCount > 0
          || summary.conversationCount > 0
          || summary.restoredAttachmentCount > 0
          || summary.projectCount > 0
          || summary.libraryEntryCount > 0
          || summary.mcpServerCount > 0
          || summary.restoredPrompts
        if summary.accountCount > 0 {
          LabeledContent("Connections", value: "\(summary.accountCount)")
        }
        if summary.conversationCount > 0 {
          LabeledContent("Chats", value: "\(summary.conversationCount)")
        }
        if summary.restoredAttachmentCount > 0 {
          LabeledContent("Attachments", value: "\(summary.restoredAttachmentCount)")
        }
        if summary.projectCount > 0 {
          LabeledContent("Projects", value: "\(summary.projectCount)")
        }
        if summary.libraryEntryCount > 0 {
          LabeledContent("Library Files", value: "\(summary.libraryEntryCount)")
        }
        if summary.mcpServerCount > 0 {
          LabeledContent("MCP Servers", value: "\(summary.mcpServerCount)")
        }
        if summary.restoredPrompts {
          let label = summary.globalPromptPresets.isEmpty
            ? "Default prompt"
            : "\(summary.globalPromptPresets.count) saved"
          LabeledContent("Prompts", value: label)
        }
        if !hasRestoredItems {
          Text("No new items needed to be added.")
            .font(.subheadline)
            .foregroundStyle(theme.secondaryForegroundColor)
        }
      }
      .listRowBackground(theme.surfaceColor)

      if !summary.importedAccountLabels.isEmpty || !summary.importedMCPServerNames.isEmpty {
        Section {
          ForEach(summary.importedAccountLabels, id: \.self) { label in
            Label(label, systemImage: "key.horizontal")
          }
          ForEach(summary.importedMCPServerNames, id: \.self) { name in
            Label(name, systemImage: "shippingbox")
          }
        } header: {
          Text("Re-enter Credentials")
        } footer: {
          Text("API keys and MCP tokens are never included in backups. Open Connections or MCP Servers to enter credentials before chatting.")
            .foregroundStyle(theme.secondaryForegroundColor)
        }
        .listRowBackground(theme.surfaceColor)
      }

      if !summary.warnings.isEmpty || cleanupWarning != nil {
        Section("Attention") {
          ForEach(Array(summary.warnings.enumerated()), id: \.offset) { _, warning in
            Label {
              Text(warning)
                .font(.caption)
                .foregroundStyle(Color.orange)
            } icon: {
              Image(systemName: "exclamationmark.triangle.fill")
                .font(.caption)
                .foregroundStyle(Color.orange)
            }
          }
          if let cleanupWarning {
            Text(cleanupWarning)
              .font(.caption)
              .foregroundStyle(Color.orange)
          }
        }
        .listRowBackground(theme.surfaceColor)
      }

      Section {
        Button {
          dismiss()
        } label: {
          Text("Done")
            .fontWeight(.semibold)
            .frame(maxWidth: .infinity)
        }
      }
      .listRowBackground(theme.surfaceColor)
    }
    .scrollContentBackground(.hidden)
    .foregroundStyle(theme.primaryForegroundColor)
    .background(AppThemeBackground(theme: theme))
  }

  private func loadManifest() async {
    do {
      let inspection = try await dataPortability.inspectBackupArchive(from: archiveURL)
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
      let summary = await dataPortability.importBackupArchive(
        from: archiveURL,
        strategy: strategy,
        selection: selection
      )
      if let summary {
        let warning = dataPortability.errorMessage
        dataPortability.errorMessage = nil
        dataPortability.statusMessage = nil
        step = .completed(summary, cleanupWarning: warning)
      } else {
        localError = dataPortability.errorMessage ?? "Backup restore failed."
        dataPortability.errorMessage = nil
        step = previousStep
      }
    }
  }
}
