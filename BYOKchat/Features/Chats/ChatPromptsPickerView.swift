import AppFoundation
import BYOKchatProviderCore
import SwiftUI

struct ChatPromptsPickerView: View {
  @Bindable var preferences: AppPreferencesModel
  let chats: ChatManagementModel
  let activeProject: ChatProject?
  let allProjects: [ChatProject]
  let onSelect: (ProjectPromptPreset) -> Void

  @Environment(\.appFoundationTheme) private var theme
  @Environment(\.dismiss) private var dismiss
  @State private var searchText = ""
  @State private var showManagePrompts = false

  private var trimmedQuery: String {
    searchText.trimmingCharacters(in: .whitespacesAndNewlines)
  }

  private var hasAnyPrompts: Bool {
    !preferences.globalPromptPresets.isEmpty
      || allProjects.contains { !$0.projectPromptPresets.isEmpty }
  }

  private var groups: [PromptPresetPickerGroup] {
    GlobalPromptPresetPolicy.pickerGroups(
      activeProject: activeProject,
      allProjects: allProjects,
      globalPrompts: preferences.globalPromptPresets,
      query: searchText
    )
  }

  var body: some View {
    NavigationStack {
      Group {
        if groups.isEmpty {
          emptyState
        } else {
          promptList
        }
      }
      .background(AppThemeBackground(theme: theme))
      .foregroundStyle(theme.primaryForegroundColor)
      .navigationTitle("Prompts")
      .navigationBarTitleDisplayMode(.inline)
      .searchable(text: $searchText, prompt: "Search prompts")
      .toolbar {
        ToolbarItem(placement: .topBarLeading) {
          Button("Close", systemImage: "xmark") {
            dismiss()
          }
        }
        ToolbarItem(placement: .topBarTrailing) {
          Button("Manage") {
            showManagePrompts = true
          }
        }
      }
    }
    .sheet(isPresented: $showManagePrompts) {
      NavigationStack {
        PromptsSettingsView(
          preferences: preferences,
          chats: chats,
          showsCloseButton: true
        )
      }
      .environment(\.appFoundationTheme, theme)
      .presentationDetents([.large])
      .presentationDragIndicator(.visible)
    }
  }

  @ViewBuilder
  private var emptyState: some View {
    if !trimmedQuery.isEmpty, hasAnyPrompts {
      ContentUnavailableView.search(text: trimmedQuery)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    } else {
      ContentUnavailableView {
        Label("No Reusable Prompts", systemImage: "text.bubble")
      } description: {
        Text(
          "Save global prompts in Settings or project prompts inside any project to quickly insert them into chats."
        )
      } actions: {
        Button("Manage Prompts") {
          showManagePrompts = true
        }
        .buttonStyle(.borderedProminent)
        .tint(theme.accentColor)
      }
      .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
  }

  private var promptList: some View {
    List {
      ForEach(groups) { group in
        Section {
          ForEach(group.presets) { preset in
            Button {
              onSelect(preset)
              dismiss()
            } label: {
              VStack(alignment: .leading, spacing: 4) {
                Text(preset.name)
                  .font(.body.weight(.medium))
                  .foregroundStyle(theme.primaryForegroundColor)
                  .lineLimit(1)
                Text(preset.prompt)
                  .font(.caption)
                  .foregroundStyle(theme.secondaryForegroundColor)
                  .lineLimit(3)
                  .multilineTextAlignment(.leading)
              }
              .frame(maxWidth: .infinity, alignment: .leading)
              .padding(.vertical, 2)
              .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
          }
        } header: {
          groupHeader(group)
        }
        .listRowBackground(theme.surfaceColor)
      }
    }
    .listStyle(.insetGrouped)
    .scrollContentBackground(.hidden)
  }

  @ViewBuilder
  private func groupHeader(_ group: PromptPresetPickerGroup) -> some View {
    switch group {
    case .global:
      Label("Global", systemImage: "globe")
        .foregroundStyle(theme.secondaryForegroundColor)
    case .project(let project, _):
      HStack(spacing: 6) {
        ProjectIconView(project: project, size: 18)
        Text(project.name)
          .foregroundStyle(theme.secondaryForegroundColor)
        if project.id == activeProject?.id {
          Text("Current")
            .font(.caption2.weight(.semibold))
            .textCase(nil)
            .foregroundStyle(theme.accentColor)
            .padding(.horizontal, 6)
            .padding(.vertical, 2)
            .background(theme.accentColor.opacity(0.14), in: Capsule())
        }
      }
    }
  }
}
