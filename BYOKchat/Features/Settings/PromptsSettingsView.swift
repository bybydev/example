import AppFoundation
import BYOKchatProviderCore
import SwiftUI

struct PromptsSettingsView: View {
  @Bindable var preferences: AppPreferencesModel
  let chats: ChatManagementModel
  var showsCloseButton = false

  @Environment(\.appFoundationTheme) private var theme
  @Environment(\.scenePhase) private var scenePhase
  @Environment(\.dismiss) private var dismiss

  @State private var text: String
  @State private var lastSyncedPreference: String
  @State private var confirmClear = false
  @State private var editorTarget: EditorTarget?
  @State private var promptToDelete: ProjectPromptPreset?
  @FocusState private var isEditorFocused: Bool

  private enum EditorTarget: Identifiable {
    case create
    case edit(ProjectPromptPreset)

    var id: String {
      switch self {
      case .create: "create"
      case .edit(let preset): preset.id
      }
    }

    var existing: ProjectPromptPreset? {
      switch self {
      case .create: nil
      case .edit(let preset): preset
      }
    }
  }

  init(
    preferences: AppPreferencesModel,
    chats: ChatManagementModel,
    showsCloseButton: Bool = false
  ) {
    self.preferences = preferences
    self.chats = chats
    self.showsCloseButton = showsCloseButton
    let initial = AppPreferencesModel.normalizedSystemPrompt(preferences.defaultSystemPrompt)
    _text = State(initialValue: initial)
    _lastSyncedPreference = State(initialValue: initial)
  }

  private var trimmedText: String {
    AppPreferencesModel.normalizedSystemPrompt(text)
  }

  private var atPromptLimit: Bool {
    preferences.globalPromptPresets.count >= GlobalPromptPresetPolicy.maxCount
  }

  var body: some View {
    Form {
      defaultSystemPromptSection
      reusablePromptsSection
    }
    .scrollDismissesKeyboard(.interactively)
    .scrollContentBackground(.hidden)
    .foregroundStyle(theme.primaryForegroundColor)
    .background(AppThemeBackground(theme: theme))
    .navigationTitle("Prompts")
    .navigationBarTitleDisplayMode(.inline)
    .toolbar {
      if showsCloseButton {
        ToolbarItem(placement: .topBarLeading) {
          Button("Close", systemImage: "xmark") {
            isEditorFocused = false
            text = trimmedText
            commitIfNeeded()
            dismiss()
          }
        }
      }
      if isEditorFocused {
        ToolbarItem(placement: .topBarTrailing) {
          Button("Done") {
            isEditorFocused = false
            text = trimmedText
            commitIfNeeded()
          }
          .fontWeight(.semibold)
        }
      }
    }
    .sheet(item: $editorTarget) { target in
      let existing = target.existing
      let otherNames = Set(
        preferences.globalPromptPresets
          .filter { $0.id != existing?.id }
          .map { $0.name.trimmingCharacters(in: .whitespacesAndNewlines).lowercased() }
      )
      GlobalPromptPresetEditorView(
        existing: existing,
        existingNames: otherNames,
        atLimit: existing == nil && atPromptLimit
      ) { preset in
        preferences.upsertGlobalPromptPreset(preset)
      }
      .environment(\.appFoundationTheme, theme)
    }
    .alert("Clear default system prompt?", isPresented: $confirmClear) {
      Button("Cancel", role: .cancel) {}
      Button("Clear", role: .destructive) {
        isEditorFocused = false
        text = ""
        commitIfNeeded()
      }
    } message: {
      Text("New conversations will start without a default system prompt.")
    }
    .confirmationDialog(
      promptToDelete.map { "Delete \"\($0.name)\"?" } ?? "Delete prompt?",
      isPresented: Binding(
        get: { promptToDelete != nil },
        set: { if !$0 { promptToDelete = nil } }
      ),
      titleVisibility: .visible
    ) {
      Button("Delete Prompt", role: .destructive) {
        guard let target = promptToDelete else { return }
        promptToDelete = nil
        preferences.deleteGlobalPromptPreset(target.id)
      }
      Button("Cancel", role: .cancel) { promptToDelete = nil }
    } message: {
      Text("This removes the reusable prompt from Settings and all chat prompt pickers.")
    }
    .task(id: text) {
      try? await Task.sleep(for: .milliseconds(350))
      guard !Task.isCancelled else { return }
      commitIfNeeded()
    }
    .onChange(of: isEditorFocused) { _, focused in
      if !focused {
        text = trimmedText
        commitIfNeeded()
      }
    }
    .onChange(of: preferences.defaultSystemPrompt) { _, updated in
      let normalized = AppPreferencesModel.normalizedSystemPrompt(updated)
      guard normalized != lastSyncedPreference else { return }
      lastSyncedPreference = normalized
      text = normalized
    }
    .onChange(of: scenePhase) { _, phase in
      if phase != .active {
        commitIfNeeded()
      }
    }
    .onDisappear {
      commitIfNeeded()
    }
  }

  private var defaultSystemPromptSection: some View {
    Section {
      ZStack(alignment: .topLeading) {
        TextEditor(text: $text)
          .font(.body)
          .scrollContentBackground(.hidden)
          .frame(minHeight: 140)
          .focused($isEditorFocused)
          .accessibilityLabel("Default System Prompt")

        if text.isEmpty {
          Text("e.g. Be concise, direct, and explain trade-offs clearly.")
            .font(.body)
            .foregroundStyle(theme.secondaryForegroundColor.opacity(0.65))
            .padding(.top, 8)
            .padding(.leading, 5)
            .allowsHitTesting(false)
            .accessibilityHidden(true)
        }
      }

      if !trimmedText.isEmpty {
        Button("Clear Default Prompt", role: .destructive) {
          if trimmedText.count > 40 {
            confirmClear = true
          } else {
            isEditorFocused = false
            text = ""
            commitIfNeeded()
          }
        }
      }
    } header: {
      HStack {
        Text("Default System Prompt")
        Spacer()
        if !trimmedText.isEmpty {
          Text(GlobalPromptPresetPolicy.lengthSummary(for: trimmedText))
            .font(.caption)
            .monospacedDigit()
            .textCase(nil)
        }
      }
      .foregroundStyle(theme.secondaryForegroundColor)
    } footer: {
      Text(
        "Copied into new conversations unless a project defines its own instructions. Existing conversations with messages are unchanged."
      )
      .foregroundStyle(theme.secondaryForegroundColor)
    }
    .listRowBackground(theme.surfaceColor)
  }

  private var reusablePromptsSection: some View {
    Section {
      if preferences.globalPromptPresets.isEmpty {
        HStack(spacing: 10) {
          Image(systemName: "text.badge.plus")
            .font(.subheadline.weight(.medium))
            .foregroundStyle(theme.secondaryForegroundColor)
          Text("No global prompts yet. Save prompts you reuse across conversations.")
            .font(.footnote)
            .foregroundStyle(theme.secondaryForegroundColor)
            .fixedSize(horizontal: false, vertical: true)
        }
        .padding(.vertical, 4)
      } else {
        ForEach(preferences.globalPromptPresets) { preset in
          Button {
            isEditorFocused = false
            editorTarget = .edit(preset)
          } label: {
            VStack(alignment: .leading, spacing: 3) {
              Text(preset.name)
                .font(.body.weight(.medium))
                .foregroundStyle(theme.primaryForegroundColor)
                .lineLimit(1)
              Text(preset.prompt)
                .font(.caption)
                .foregroundStyle(theme.secondaryForegroundColor)
                .lineLimit(2)
                .multilineTextAlignment(.leading)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.vertical, 2)
            .contentShape(Rectangle())
          }
          .buttonStyle(.plain)
          .swipeActions(edge: .trailing, allowsFullSwipe: false) {
            Button("Delete", role: .destructive) {
              promptToDelete = preset
            }
          }
          .contextMenu {
            Button("Edit", systemImage: "pencil") {
              isEditorFocused = false
              editorTarget = .edit(preset)
            }
            Button("Delete", systemImage: "trash", role: .destructive) {
              promptToDelete = preset
            }
          }
        }
      }

      Button {
        isEditorFocused = false
        editorTarget = .create
      } label: {
        Label("Add Prompt", systemImage: "plus")
      }
      .disabled(atPromptLimit)
    } header: {
      HStack {
        Text("Reusable Prompts")
        Spacer()
        if !preferences.globalPromptPresets.isEmpty {
          Text("\(preferences.globalPromptPresets.count)/\(GlobalPromptPresetPolicy.maxCount)")
            .font(.caption)
            .monospacedDigit()
            .textCase(nil)
        }
      }
      .foregroundStyle(theme.secondaryForegroundColor)
    } footer: {
      Text(
        atPromptLimit
          ? "Maximum of \(GlobalPromptPresetPolicy.maxCount) global prompts reached."
          : "Available in every chat alongside project prompts."
      )
      .foregroundStyle(theme.secondaryForegroundColor)
    }
    .listRowBackground(theme.surfaceColor)
  }

  private func commitIfNeeded() {
    let normalized = trimmedText
    let previous = AppPreferencesModel.normalizedSystemPrompt(preferences.defaultSystemPrompt)
    lastSyncedPreference = normalized
    if preferences.defaultSystemPrompt != normalized {
      preferences.defaultSystemPrompt = normalized
    }
    if previous != normalized {
      Task {
        await chats.syncDefaultSystemPrompt(from: previous, to: normalized)
      }
    }
  }
}

struct GlobalPromptPresetEditorView: View {
  let existing: ProjectPromptPreset?
  let existingNames: Set<String>
  let atLimit: Bool
  let save: (ProjectPromptPreset) -> String?

  @Environment(\.dismiss) private var dismiss
  @Environment(\.appFoundationTheme) private var theme
  @State private var name: String
  @State private var prompt: String
  @State private var saveError: String?
  @FocusState private var focusedField: Field?

  private enum Field {
    case name
    case prompt
  }

  init(
    existing: ProjectPromptPreset?,
    existingNames: Set<String>,
    atLimit: Bool = false,
    save: @escaping (ProjectPromptPreset) -> String?
  ) {
    self.existing = existing
    self.existingNames = existingNames
    self.atLimit = atLimit
    self.save = save
    _name = State(initialValue: existing?.name ?? "")
    _prompt = State(initialValue: existing?.prompt ?? "")
  }

  private var trimmedName: String {
    name.trimmingCharacters(in: .whitespacesAndNewlines)
  }

  private var trimmedPrompt: String {
    prompt.trimmingCharacters(in: .whitespacesAndNewlines)
  }

  private var nameError: String? {
    if atLimit {
      return GlobalPromptPresetError.tooManyPresets.localizedDescription
    }
    guard !trimmedName.isEmpty else { return nil }
    if trimmedName.count > GlobalPromptPresetPolicy.maxNameLength {
      return GlobalPromptPresetError.nameTooLong.localizedDescription
    }
    if existingNames.contains(trimmedName.lowercased()) {
      return GlobalPromptPresetError.duplicateName.localizedDescription
    }
    return nil
  }

  private var canSave: Bool {
    !atLimit && !trimmedName.isEmpty && !trimmedPrompt.isEmpty && nameError == nil
  }

  var body: some View {
    NavigationStack {
      Form {
        if let saveError {
          Section {
            Label(saveError, systemImage: "exclamationmark.triangle.fill")
              .font(.footnote)
              .foregroundStyle(.red)
          }
          .listRowBackground(theme.surfaceColor)
        }

        Section {
          TextField("e.g. Summarize key points", text: $name)
            .focused($focusedField, equals: .name)
        } header: {
          Text("Name")
            .foregroundStyle(theme.secondaryForegroundColor)
        } footer: {
          if let nameError {
            Text(nameError)
              .foregroundStyle(.red)
          }
        }
        .listRowBackground(theme.surfaceColor)

        Section {
          ZStack(alignment: .topLeading) {
            TextEditor(text: $prompt)
              .font(.body)
              .scrollContentBackground(.hidden)
              .frame(minHeight: 180)
              .focused($focusedField, equals: .prompt)
              .accessibilityLabel("Prompt Text")

            if prompt.isEmpty {
              Text("Write a reusable prompt to insert into chats…")
                .font(.body)
                .foregroundStyle(theme.secondaryForegroundColor.opacity(0.65))
                .padding(.top, 8)
                .padding(.leading, 5)
                .allowsHitTesting(false)
                .accessibilityHidden(true)
            }
          }
        } header: {
          HStack {
            Text("Prompt")
            Spacer()
            if !trimmedPrompt.isEmpty {
              Text(trimmedPrompt.count == 1 ? "1 char" : "\(trimmedPrompt.count) chars")
                .font(.caption)
                .monospacedDigit()
                .textCase(nil)
            }
          }
          .foregroundStyle(theme.secondaryForegroundColor)
        }
        .listRowBackground(theme.surfaceColor)
      }
      .scrollDismissesKeyboard(.interactively)
      .scrollContentBackground(.hidden)
      .foregroundStyle(theme.primaryForegroundColor)
      .background(AppThemeBackground(theme: theme))
      .navigationTitle(existing == nil ? "New Global Prompt" : "Edit Global Prompt")
      .navigationBarTitleDisplayMode(.inline)
      .toolbar {
        ToolbarItem(placement: .cancellationAction) {
          Button("Cancel") { dismiss() }
        }
        ToolbarItem(placement: .confirmationAction) {
          Button("Save") { saveValue() }
            .disabled(!canSave)
        }
      }
      .onAppear {
        if existing == nil {
          focusedField = .name
        }
      }
    }
  }

  private func saveValue() {
    guard canSave else { return }
    let value = ProjectPromptPreset(
      id: existing?.id ?? UUID().uuidString.lowercased(),
      name: trimmedName,
      prompt: trimmedPrompt
    )
    if let error = save(value) {
      saveError = error
    } else {
      dismiss()
    }
  }
}
