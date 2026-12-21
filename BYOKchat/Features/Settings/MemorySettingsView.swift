import AppFoundation
import BYOKchatProviderCore
import SwiftUI

struct MemorySettingsView: View {
  @Bindable var memory: MemoryManagementModel
  let purchases: BYOKPurchaseStore

  @Environment(\.appFoundationTheme) private var theme
  @State private var editorTarget: EditorTarget?
  @State private var confirmEnableSavedMemories = false
  @State private var confirmClearAll = false
  @State private var showChatSearchUpsell = false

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

  private var savedMemoriesBinding: Binding<Bool> {
    Binding(
      get: { memory.settings.savedMemoriesEnabled },
      set: { enabled in
        Task { await memory.setSavedMemoriesEnabled(enabled) }
      }
    )
  }

  private var referencePastChatsBinding: Binding<Bool> {
    Binding(
      get: { purchases.hasPro && memory.settings.referencePastChatsEnabled },
      set: { enabled in
        if !purchases.hasPro {
          showChatSearchUpsell = true
          return
        }
        Task { await memory.setReferencePastChatsEnabled(enabled) }
      }
    )
  }

  var body: some View {
    Form {
      Section {
        if purchases.hasPro {
          Toggle("Reference Past Chats", isOn: referencePastChatsBinding)
        } else {
          HStack(spacing: 8) {
            Text("Reference Past Chats")
              .foregroundStyle(theme.primaryForegroundColor)
            Text("PRO")
              .font(.caption2.weight(.bold))
              .foregroundStyle(theme.accentColor)
              .padding(.horizontal, 6)
              .padding(.vertical, 2)
              .background(
                Capsule(style: .continuous)
                  .fill(theme.accentColor.opacity(0.15))
              )
            Spacer()
            Toggle("Reference Past Chats", isOn: .constant(false))
              .labelsHidden()
          }
          .allowsHitTesting(false)
          .accessibilityHidden(true)
          .overlay {
            Button {
              showChatSearchUpsell = true
            } label: {
              Color.clear
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Reference Past Chats, Pro")
            .accessibilityHint("Shows BYOK Pro upgrade options.")
          }
        }
      } footer: {
        Text(
          "Let AI search your earlier conversations locally using Pro full-text search. Excludes the current chat and Starter Preview."
        )
        .foregroundStyle(theme.secondaryForegroundColor)
      }
      .listRowBackground(theme.surfaceColor)

      Section {
        Toggle("Saved Memories", isOn: savedMemoriesBinding)
      } footer: {
        Text(
          "Allow AI to remember key facts and preferences across all providers. Saved memories are stored locally and sent with chats while enabled."
        )
        .foregroundStyle(theme.secondaryForegroundColor)
      }
      .listRowBackground(theme.surfaceColor)

      Section {
        if memory.items.isEmpty {
          Text("No saved memories yet. Enable Saved Memories or tap + to add one manually.")
            .font(.subheadline)
            .foregroundStyle(theme.secondaryForegroundColor)
        } else {
          ForEach(memory.items) { item in
            Button {
              editorTarget = .edit(item)
            } label: {
              HStack(alignment: .top, spacing: 10) {
                Text(item.content)
                  .font(.subheadline)
                  .foregroundStyle(theme.primaryForegroundColor)
                  .multilineTextAlignment(.leading)
                  .frame(maxWidth: .infinity, alignment: .leading)

                Image(systemName: "chevron.right")
                  .font(.caption.weight(.semibold))
                  .foregroundStyle(theme.secondaryForegroundColor.opacity(0.7))
                  .padding(.top, 3)
              }
              .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .swipeActions(edge: .trailing, allowsFullSwipe: true) {
              Button(role: .destructive) {
                Task { await memory.deleteMemory(id: item.id) }
              } label: {
                Label("Delete", systemImage: "trash")
              }
            }
          }

          Button("Clear All Memories", role: .destructive) {
            confirmClearAll = true
          }
        }
      } header: {
        HStack {
          Text("Memories (\(memory.items.count) / \(MemoryStore.maxItems))")
          Spacer()
          Button {
            if memory.settings.savedMemoriesEnabled {
              editorTarget = .create
            } else {
              confirmEnableSavedMemories = true
            }
          } label: {
            Image(systemName: "plus")
              .font(.subheadline.weight(.semibold))
          }
          .disabled(memory.atLimit)
          .accessibilityLabel("Add memory")
        }
      }
      .listRowBackground(theme.surfaceColor)
    }
    .scrollContentBackground(.hidden)
    .foregroundStyle(theme.primaryForegroundColor)
    .background(AppThemeBackground(theme: theme))
    .navigationTitle("Memory")
    .navigationBarTitleDisplayMode(.inline)
    .task {
      await memory.refreshFromStore()
    }
    .sheet(item: $editorTarget) { target in
      MemoryItemEditorSheet(existing: target.existing) { content in
        if let existing = target.existing {
          return await memory.updateMemory(id: existing.id, content: content)
        } else {
          return await memory.addMemory(content)
        }
      }
      .environment(\.appFoundationTheme, theme)
    }
    .sheet(isPresented: $showChatSearchUpsell) {
      BYOKProUpsellFlow(feature: .chatSearch)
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
      Text("This removes all saved memories from this device. Your conversations are unaffected.")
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

private struct MemoryItemEditorSheet: View {
  let existing: MemoryItem?
  let onSave: @MainActor (String) async -> Bool

  @Environment(\.appFoundationTheme) private var theme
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
    NavigationStack {
      Form {
        Section {
          TextField(
            "e.g. iOS developer working in Swift 6",
            text: $draft,
            axis: .vertical
          )
          .lineLimit(3...6)
          .focused($isFocused)
        } footer: {
          HStack {
            Text("Keep each memory short and reusable across chats.")
            Spacer()
            Text("\(min(normalizedDraft.count, MemoryStore.maxItemLength))/\(MemoryStore.maxItemLength)")
              .monospacedDigit()
          }
          .foregroundStyle(theme.secondaryForegroundColor)
        }
        .listRowBackground(theme.surfaceColor)
      }
      .scrollContentBackground(.hidden)
      .foregroundStyle(theme.primaryForegroundColor)
      .background(AppThemeBackground(theme: theme))
      .navigationTitle(existing == nil ? "New Memory" : "Edit Memory")
      .navigationBarTitleDisplayMode(.inline)
      .toolbar {
        ToolbarItem(placement: .cancellationAction) {
          Button("Cancel") { dismiss() }
        }
        ToolbarItem(placement: .confirmationAction) {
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
          .fontWeight(.semibold)
          .disabled(normalizedDraft.isEmpty || isSaving)
        }
      }
      .onAppear {
        isFocused = true
      }
    }
  }
}
