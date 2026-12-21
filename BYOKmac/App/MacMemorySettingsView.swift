import BYOKchatProviderCore
import MacAppFoundation
import SwiftUI

struct MacMemorySettingsCard: View {
  let memory: MacMemoryModel?
  let purchaseManager: PurchaseManager
  let onManageMemories: () -> Void

  @Environment(\.macAppTheme) private var theme

  var body: some View {
    if let memory {
      content(memory: memory)
    } else {
      MacSettingsCard("Memory") {
        Text("Memory is unavailable while the workspace is loading.")
          .font(.system(size: 12))
          .foregroundStyle(theme.textSecondary)
      }
    }
  }

  @ViewBuilder
  private func content(memory: MacMemoryModel) -> some View {
    let savedMemoriesBinding = Binding<Bool>(
      get: { memory.settings.savedMemoriesEnabled },
      set: { enabled in
        Task { await memory.setSavedMemoriesEnabled(enabled) }
      }
    )

    let referencePastChatsBinding = Binding<Bool>(
      get: { purchaseManager.hasPro && memory.settings.referencePastChatsEnabled },
      set: { enabled in
        if !purchaseManager.hasPro {
          MacProAccess.requestUpgrade(.chatSearch)
          return
        }
        Task { await memory.setReferencePastChatsEnabled(enabled) }
      }
    )

    MacSettingsCard("Memory") {
      VStack(alignment: .leading, spacing: 10) {
        VStack(alignment: .leading, spacing: 4) {
          HStack {
            Text("Saved Memories")
              .font(.system(size: 13, weight: .medium))
              .foregroundStyle(theme.textPrimary)
            Spacer()
            Toggle("Saved Memories", isOn: savedMemoriesBinding)
              .labelsHidden()
              .toggleStyle(.switch)
              .controlSize(.small)
              .tint(theme.accent)
          }
          Text("Remember durable facts and preferences locally across all providers.")
            .font(.system(size: 11.5))
            .foregroundStyle(theme.textSecondary)
            .fixedSize(horizontal: false, vertical: true)
        }

        MacSettingsDivider()

        HStack(alignment: .center, spacing: 10) {
          VStack(alignment: .leading, spacing: 4) {
            HStack(spacing: 6) {
              Text("Saved Memories List")
                .font(.system(size: 13, weight: .medium))
                .foregroundStyle(theme.textPrimary)
              Text("\(memory.items.count) / \(MemoryStore.maxItems)")
                .font(.caption2.weight(.medium))
                .monospacedDigit()
                .foregroundStyle(theme.textSecondary)
                .padding(.horizontal, 6)
                .padding(.vertical, 2)
                .background(theme.codeSurface, in: Capsule())
            }
            Text("View, add, edit, or clear saved memories.")
              .font(.system(size: 11.5))
              .foregroundStyle(theme.textSecondary)
              .fixedSize(horizontal: false, vertical: true)
          }

          Spacer(minLength: 8)

          Button("Manage…", action: onManageMemories)
            .buttonStyle(MacSettingsButtonStyle())
        }

        MacSettingsDivider()

        VStack(alignment: .leading, spacing: 4) {
          HStack(spacing: 6) {
            Text("Reference Past Chats")
              .font(.system(size: 13, weight: .medium))
              .foregroundStyle(theme.textPrimary)
            if !purchaseManager.hasPro {
              Text("PRO")
                .font(.system(size: 9.5, weight: .bold))
                .foregroundStyle(theme.accent)
                .padding(.horizontal, 5)
                .padding(.vertical, 2)
                .background(
                  Capsule(style: .continuous)
                    .fill(theme.accent.opacity(0.15))
                )
            }
            Spacer()
            if purchaseManager.hasPro {
              Toggle("Reference Past Chats", isOn: referencePastChatsBinding)
                .labelsHidden()
                .toggleStyle(.switch)
                .controlSize(.small)
                .tint(theme.accent)
            } else {
              Button("Unlock Pro") {
                MacProAccess.requestUpgrade(.chatSearch)
              }
              .buttonStyle(MacSettingsButtonStyle())
            }
          }
          Text("Let AI search earlier conversations locally via Pro full-text search.")
            .font(.system(size: 11.5))
            .foregroundStyle(theme.textSecondary)
            .fixedSize(horizontal: false, vertical: true)
        }
      }
    }
    .task {
      await memory.refreshFromStore()
    }
    .alert(
      "Memory Error",
      isPresented: Binding(
        get: { memory.errorMessage != nil },
        set: { if !$0 { memory.errorMessage = nil } }
      )
    ) {
      Button("OK") { memory.errorMessage = nil }
    } message: {
      Text(memory.errorMessage ?? "Unknown error")
    }
  }
}

struct MacManageMemoriesSheet: View {
  let memory: MacMemoryModel

  @Environment(\.macAppTheme) private var theme
  @Environment(\.dismiss) private var dismiss
  @State private var editorTarget: EditorTarget?
  @State private var confirmEnableSavedMemories = false
  @State private var confirmClearAll = false

  private enum EditorTarget: Identifiable {
    case create
    case edit(MemoryItem)

    var id: String {
      switch self {
      case .create: "create"
      case .edit(let item): item.id
      }
    }

    var existing: MemoryItem? {
      switch self {
      case .create: nil
      case .edit(let item): item
      }
    }
  }

  var body: some View {
    VStack(alignment: .leading, spacing: 0) {
      VStack(alignment: .leading, spacing: 10) {
        HStack(spacing: 8) {
          Text("Saved Memories")
            .font(.headline)
            .foregroundStyle(theme.textPrimary)

          Text("\(memory.items.count) / \(MemoryStore.maxItems)")
            .font(.caption2.weight(.medium))
            .monospacedDigit()
            .foregroundStyle(theme.textSecondary)
            .padding(.horizontal, 6)
            .padding(.vertical, 2)
            .background(theme.codeSurface, in: Capsule())

          Spacer()
        }

        HStack(spacing: 8) {
          Button {
            if memory.settings.savedMemoriesEnabled {
              editorTarget = .create
            } else {
              confirmEnableSavedMemories = true
            }
          } label: {
            Label("Add Memory", systemImage: "plus")
          }
          .buttonStyle(MacSettingsButtonStyle())
          .disabled(memory.atLimit)

          Spacer()

          if !memory.items.isEmpty {
            Button("Clear All") {
              confirmClearAll = true
            }
            .buttonStyle(MacSettingsButtonStyle(isDestructive: true))
          }
        }
      }
      .padding(16)

      MacSettingsDivider()

      ScrollView {
        if memory.items.isEmpty {
          Text("No saved memories yet. Enable Saved Memories or add one manually.")
            .font(.system(size: 12))
            .foregroundStyle(theme.textSecondary)
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(16)
        } else {
          VStack(alignment: .leading, spacing: 0) {
            ForEach(Array(memory.items.enumerated()), id: \.element.id) { index, item in
              if index > 0 {
                MacSettingsDivider()
                  .padding(.vertical, 8)
              }
              HStack(alignment: .center, spacing: 8) {
                Text(item.content)
                  .font(.system(size: 12.5))
                  .foregroundStyle(theme.textPrimary)
                  .fixedSize(horizontal: false, vertical: true)
                  .frame(maxWidth: .infinity, alignment: .leading)

                Button("Edit") {
                  editorTarget = .edit(item)
                }
                .buttonStyle(MacSettingsButtonStyle())

                Button {
                  Task { await memory.deleteMemory(id: item.id) }
                } label: {
                  Image(systemName: "trash")
                }
                .buttonStyle(MacSettingsButtonStyle(isDestructive: true))
                .accessibilityLabel("Delete memory")
              }
            }
          }
          .padding(16)
        }
      }
      .scrollContentBackground(.hidden)
      .frame(minHeight: 160, maxHeight: 320)

      MacSettingsDivider()

      HStack {
        Spacer()
        Button("Done") { dismiss() }
          .keyboardShortcut(.cancelAction)
          .buttonStyle(.borderedProminent)
      }
      .padding(16)
    }
    .frame(width: 480)
    .background(theme.canvas)
    .foregroundStyle(theme.textPrimary)
    .tint(theme.accent)
    .task {
      await memory.refreshFromStore()
    }
    .sheet(item: $editorTarget) { target in
      MacMemoryItemEditorSheet(existing: target.existing) { draft in
        if let existing = target.existing {
          return await memory.updateMemory(id: existing.id, content: draft)
        } else {
          return await memory.addMemory(draft)
        }
      }
    }
    .alert("Turn on Saved Memories?", isPresented: $confirmEnableSavedMemories) {
      Button("Cancel", role: .cancel) {}
      Button("Turn On & Add") {
        Task {
          await memory.setSavedMemoriesEnabled(true)
          if memory.settings.savedMemoriesEnabled {
            editorTarget = .create
          }
        }
      }
    } message: {
      Text(
        "Saved Memories is currently off. Turn it on to add a memory and share saved memories with your chats."
      )
    }
    .alert("Clear all saved memories?", isPresented: $confirmClearAll) {
      Button("Cancel", role: .cancel) {}
      Button("Clear All", role: .destructive) {
        Task { await memory.clearAllMemories() }
      }
    } message: {
      Text("This removes all saved memories from this Mac. Your conversations are unaffected.")
    }
    .alert(
      "Memory Error",
      isPresented: Binding(
        get: { memory.errorMessage != nil },
        set: { if !$0 { memory.errorMessage = nil } }
      )
    ) {
      Button("OK") { memory.errorMessage = nil }
    } message: {
      Text(memory.errorMessage ?? "Unknown error")
    }
  }
}

private struct MacMemoryItemEditorSheet: View {
  let existing: MemoryItem?
  let onSave: @MainActor (String) async -> Bool

  @Environment(\.macAppTheme) private var theme
  @Environment(\.dismiss) private var dismiss
  @State private var draft: String
  @State private var isSaving = false
  @FocusState private var isFocused: Bool

  init(
    existing: MemoryItem?,
    onSave: @escaping @MainActor (String) async -> Bool
  ) {
    self.existing = existing
    self.onSave = onSave
    _draft = State(initialValue: existing?.content ?? "")
  }

  private var normalizedDraft: String {
    MemoryStore.normalizeContent(draft)
  }

  var body: some View {
    VStack(alignment: .leading, spacing: 14) {
      Text(existing == nil ? "Add Memory" : "Edit Memory")
        .font(.system(size: 15, weight: .semibold))
        .foregroundStyle(theme.textPrimary)

      TextEditor(text: $draft)
        .font(.system(size: 13))
        .scrollContentBackground(.hidden)
        .padding(8)
        .frame(height: 92)
        .background(
          RoundedRectangle(cornerRadius: 8, style: .continuous)
            .fill(theme.surface)
        )
        .overlay {
          RoundedRectangle(cornerRadius: 8, style: .continuous)
            .strokeBorder(
              isFocused ? theme.accent.opacity(0.65) : theme.border.opacity(0.6),
              lineWidth: isFocused ? 1.5 : 1
            )
        }
        .focused($isFocused)

      HStack {
        Text("Keep each memory concise and reusable across chats.")
          .font(.system(size: 11.5))
          .foregroundStyle(theme.textSecondary)
        Spacer()
        Text("\(min(normalizedDraft.count, MemoryStore.maxItemLength))/\(MemoryStore.maxItemLength)")
          .font(.system(size: 11.5))
          .monospacedDigit()
          .foregroundStyle(theme.textSecondary)
      }

      HStack {
        Spacer()
        Button("Cancel") { dismiss() }
          .keyboardShortcut(.cancelAction)
        Button("Save") {
          guard !isSaving else { return }
          isSaving = true
          Task {
            let succeeded = await onSave(draft)
            isSaving = false
            if succeeded {
              dismiss()
            }
          }
        }
        .keyboardShortcut(.defaultAction)
        .buttonStyle(.borderedProminent)
        .disabled(normalizedDraft.isEmpty || isSaving)
      }
    }
    .padding(18)
    .frame(width: 420)
    .background(theme.canvas)
    .foregroundStyle(theme.textPrimary)
    .onAppear {
      isFocused = true
    }
  }
}
