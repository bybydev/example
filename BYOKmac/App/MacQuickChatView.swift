import AppKit
import BYOKchatProviderCore
import MacAppFoundation
import SwiftUI

struct MacQuickChatView: View {
  let model: MacAppModel
  let onToggleAlwaysOnTop: @MainActor () -> Void
  let onOpenInMainWindow: @MainActor (ConversationID?) -> Void
  let onOpenProvidersInMainWindow: @MainActor () -> Void
  let onOpenSettings: @MainActor (MacSettingsTab?) -> Void
  let onClose: @MainActor () -> Void

  @State private var toastCenter = MacToastCenter()

  private var panelShape: RoundedRectangle {
    RoundedRectangle(cornerRadius: 22, style: .continuous)
  }

  var body: some View {
    Group {
      switch model.startupState {
      case .idle:
        loadingState(stage: .preparingStorage)
      case .loading(let stage):
        loadingState(stage: stage)
      case .failed(let failure):
        failureState(failure: failure)
      case .ready:
        if let providers = model.providers,
          let chats = model.chats,
          let mcp = model.mcp,
          let workspace = model.workspace
        {
          MacQuickChatReadyView(
            model: model,
            quickChat: model.quickChat,
            preferences: model.preferences,
            providers: providers,
            chats: chats,
            mcp: mcp,
            workspace: workspace,
            toastCenter: toastCenter,
            onToggleAlwaysOnTop: onToggleAlwaysOnTop,
            onOpenInMainWindow: onOpenInMainWindow,
            onOpenProvidersInMainWindow: onOpenProvidersInMainWindow,
            onOpenSettings: onOpenSettings,
            onClose: onClose
          )
          .environment(workspace)
          .environment(mcp)
          .environment(chats)
          .environment(model.preferences)
          .environment(MacSettingsRouter.shared)
          .environment(\.macToastCenter, toastCenter)
          .environment(\.macTranscriptFontSize, CGFloat(model.preferences.transcriptFontSize))
          .macToastOverlay(toastCenter)
        } else {
          unavailableState
        }
      }
    }
    .frame(maxWidth: .infinity, maxHeight: .infinity)
    .background(MacDesignTokens.Colors.canvas, in: panelShape)
    .clipShape(panelShape)
    .overlay {
      panelShape
        .strokeBorder(MacDesignTokens.Colors.separator.opacity(0.85), lineWidth: 0.75)
    }
    .task {
      await model.start()
    }
  }

  private func loadingState(stage: MacStartupStage) -> some View {
    VStack(spacing: 12) {
      ProgressView()
        .controlSize(.regular)
      Text("Quick Chat")
        .font(.headline)
        .foregroundStyle(MacDesignTokens.Colors.textPrimary)
      Text(stage.rawValue)
        .font(.caption)
        .foregroundStyle(MacDesignTokens.Colors.textMuted)
    }
    .padding(24)
  }

  private func failureState(failure: MacStartupFailure) -> some View {
    VStack(spacing: 12) {
      Image(systemName: "exclamationmark.triangle")
        .font(.system(size: 24, weight: .medium))
        .foregroundStyle(MacDesignTokens.Colors.textMuted)
      Text(failure.title)
        .font(.headline)
        .foregroundStyle(MacDesignTokens.Colors.textPrimary)
      Text(failure.message)
        .font(.caption)
        .foregroundStyle(MacDesignTokens.Colors.textMuted)
        .multilineTextAlignment(.center)
        .lineLimit(4)
      HStack(spacing: 8) {
        Button("Try Again") {
          Task { await model.retryStartup() }
        }
        .buttonStyle(MacActionButtonStyle(.primary, size: .small))

        Button("Open Main Window") {
          onOpenInMainWindow(nil)
        }
        .buttonStyle(MacActionButtonStyle(.secondary, size: .small))
      }
    }
    .padding(24)
  }

  private var unavailableState: some View {
    VStack(spacing: 12) {
      Image(systemName: "exclamationmark.triangle")
        .font(.system(size: 24, weight: .medium))
        .foregroundStyle(MacDesignTokens.Colors.textMuted)
      Text("Chat Runtime Unavailable")
        .font(.headline)
        .foregroundStyle(MacDesignTokens.Colors.textPrimary)
      HStack(spacing: 8) {
        Button("Open Main Window") {
          onOpenInMainWindow(nil)
        }
        .buttonStyle(MacActionButtonStyle(.primary, size: .small))

        Button("Close") {
          onClose()
        }
          .buttonStyle(MacActionButtonStyle(.secondary, size: .small))
      }
    }
    .padding(24)
  }
}

private struct MacQuickChatReadyView: View {
  let model: MacAppModel
  @Bindable var quickChat: MacQuickChatModel
  @Bindable var preferences: MacPreferencesModel
  @Bindable var providers: MacProviderModel
  @Bindable var chats: MacChatSessionModel
  @Bindable var mcp: MacMCPModel
  let workspace: MacWorkspaceModel
  let toastCenter: MacToastCenter
  let onToggleAlwaysOnTop: @MainActor () -> Void
  let onOpenInMainWindow: @MainActor (ConversationID?) -> Void
  let onOpenProvidersInMainWindow: @MainActor () -> Void
  let onOpenSettings: @MainActor (MacSettingsTab?) -> Void
  let onClose: @MainActor () -> Void

  @State private var composerHeight: CGFloat = 0
  @State private var showingTargetPopover = false
  @State private var showingOverflowPopover = false
  @State private var confirmDelete = false
  @State private var preparedAnswers: [MacAnswerCacheKey: MacPreparedAnswer] = [:]

  private var conversationID: ConversationID? {
    quickChat.conversationID
  }

  private var activeConversation: ChatConversation? {
    chats.conversation(conversationID)
  }

  private var effectiveTarget: MacChatTarget? {
    quickChat.effectiveTarget(providers: providers, chats: chats)
  }

  private var headerTitle: String {
    guard let conversationID else { return "Quick Chat" }
    let title = chats.conversation(conversationID)?.title
      ?? chats.summary(conversationID)?.title
      ?? ""
    let trimmed = title.trimmingCharacters(in: .whitespacesAndNewlines)
    return trimmed.isEmpty || trimmed == "New Chat" ? "Quick Chat" : trimmed
  }

  private var configurationIssue: MacChatConfigurationIssue? {
    guard let conversationID else { return nil }
    return chats.configurationIssue(for: conversationID)
  }

  private var transcriptBottomSpace: CGFloat {
    max(108, composerHeight + 24)
  }

  private var canResetQuickChat: Bool {
    conversationID != nil
      || !quickChat.freshDraft.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
      || !quickChat.pendingAttachments.isEmpty
  }

  private var isGenerating: Bool {
    chats.isGenerating(conversationID)
  }

  var body: some View {
    VStack(spacing: 0) {
      headerBar

      Rectangle()
        .fill(MacDesignTokens.Colors.separator.opacity(0.65))
        .frame(height: 1)

      ZStack(alignment: .bottom) {
        MacTranscriptView(
          providers: providers,
          chats: chats,
          mcp: mcp,
          conversationID: conversationID,
          initialConversation: activeConversation,
          activeProject: nil,
          bottomSpace: transcriptBottomSpace,
          isActive: true,
          compactLayout: true,
          targetOverride: conversationID == nil ? effectiveTarget : nil,
          navigationTarget: nil,
          findScrollTarget: nil,
          chooseTarget: { showingTargetPopover = true },
          manageProviders: { onOpenProvidersInMainWindow() },
          openChatSettings: { onOpenInMainWindow(conversationID) },
          configureTools: { onOpenInMainWindow(conversationID) },
          openProjects: { onOpenInMainWindow(conversationID) },
          openPrompts: { onOpenSettings(.prompts) },
          applyPromptPreset: { preset in
            applyPromptPreset(preset)
          },
          onInitialLayoutReady: {}
        )
        .id(conversationID?.rawValue ?? MacQuickChatModel.freshAttachmentKey)
        .environment(\.macPreparedAnswers, preparedAnswers)
        .environment(\.macTranscriptIsActive, true)
        .environment(\.macTranscriptFind, .empty)

        VStack(spacing: 8) {
          if let issue = configurationIssue {
            MacConfigurationRepairBanner(
              issue: issue,
              switchModel: { showingTargetPopover = true },
              openProviders: { onOpenProvidersInMainWindow() }
            )
          }

          MacComposerView(
            providers: providers,
            chats: chats,
            mcp: mcp,
            conversationID: conversationID,
            hasConfigurationIssue: configurationIssue != nil,
            focusRequestID: quickChat.composerFocusRequestID,
            attachments: quickChat.pendingAttachments,
            isSending: quickChat.isSending,
            isImportingAttachments: quickChat.isImportingAttachments,
            showingTargetPopover: $showingTargetPopover,
            compactLayout: true,
            showsToolsAndProjects: false,
            draftOverride: conversationID == nil ? $quickChat.freshDraft : nil,
            targetOverride: conversationID == nil ? effectiveTarget : nil,
            onApplyTargetOverride: { newTarget in
              await quickChat.applyTarget(newTarget, providers: providers, chats: chats)
            },
            openGlobalPrompts: { onOpenSettings(.prompts) },
            manageProviders: { onOpenProvidersInMainWindow() },
            configureTools: { onOpenInMainWindow(conversationID) },
            runAttachmentImport: runAttachmentImport,
            removeAttachment: { id in
              Task { @MainActor in
                await quickChat.removeAttachment(id, appModel: model)
              }
            },
            send: { text, attachments in
              Task { @MainActor in
                await quickChat.send(text: text, attachments: attachments, appModel: model)
              }
            }
          )
        }
        .onGeometryChange(for: CGFloat.self) { geometry in
          geometry.size.height
        } action: { height in
          composerHeight = height
        }
        .padding(.horizontal, 10)
        .padding(.bottom, 10)
      }
      .frame(maxWidth: .infinity, maxHeight: .infinity)
      .clipped()
    }
    .background {
      // Panel-local keyboard shortcuts that stay scoped to Quick Chat.
      Group {
        Button("") {
          Task { @MainActor in
            await quickChat.startNewQuickChat(pendingStore: model.pendingAttachmentStore)
          }
        }
        .keyboardShortcut("n", modifiers: .command)

        Button("") {
          guard let conversationID, isGenerating else { return }
          Task { @MainActor in
            await chats.stop(conversationID)
          }
        }
        .keyboardShortcut(".", modifiers: .command)

        Button("") {
          onClose()
        }
        .keyboardShortcut("w", modifiers: .command)
      }
      .labelsHidden()
      .frame(width: 0, height: 0)
      .opacity(0)
      .accessibilityHidden(true)
    }
    .task(id: conversationID) {
      await loadActiveConversationState()
    }
    .onChange(of: chats.conversationSummaries.map(\.id)) { _, ids in
      Task { @MainActor in
        await quickChat.reconcileDeletedConversations(
          validIDs: ids,
          pendingStore: model.pendingAttachmentStore
        )
      }
    }
    .onChange(of: chats.errorMessage) { _, message in
      guard let message, quickChat.isPanelVisible, NSApp.keyWindow is MacQuickChatPanel else {
        return
      }
      toastCenter.error(message)
      chats.errorMessage = nil
    }
    .confirmationDialog(
      "Delete this conversation?",
      isPresented: $confirmDelete,
      titleVisibility: .visible
    ) {
      Button("Delete Conversation", role: .destructive) {
        Task { @MainActor in
          await quickChat.deleteActiveConversation(appModel: model)
        }
      }
      Button("Cancel", role: .cancel) {}
    } message: {
      Text("This removes the conversation from BYOK Chat history.")
    }
  }

  private var headerBar: some View {
    HStack(spacing: 4) {
      Text(headerTitle)
        .font(.system(size: 13, weight: .semibold))
        .foregroundStyle(MacDesignTokens.Colors.textPrimary)
        .lineLimit(1)
        .truncationMode(.tail)
        .allowsHitTesting(false)

      Spacer(minLength: 8)

      Button {
        onToggleAlwaysOnTop()
      } label: {
        Image(systemName: preferences.quickChatAlwaysOnTop ? "pin.fill" : "pin")
          .font(.system(size: 12, weight: .medium))
          .foregroundStyle(
            preferences.quickChatAlwaysOnTop
              ? MacDesignTokens.Colors.accent
              : MacDesignTokens.Colors.textMuted
          )
      }
      .buttonStyle(MacIconButtonStyle())
      .help(
        preferences.quickChatAlwaysOnTop
          ? "Floating above other windows — click to unpin"
          : "Float Quick Chat above other windows"
      )
      .accessibilityLabel(
        preferences.quickChatAlwaysOnTop
          ? "Unpin Quick Chat from floating on top"
          : "Float Quick Chat above other windows"
      )

      Button {
        Task { @MainActor in
          await quickChat.startNewQuickChat(pendingStore: model.pendingAttachmentStore)
        }
      } label: {
        Image(systemName: "square.and.pencil")
          .font(.system(size: 12, weight: .medium))
          .foregroundStyle(MacDesignTokens.Colors.textMuted)
      }
      .buttonStyle(MacIconButtonStyle())
      .disabled(!canResetQuickChat || quickChat.isSending)
      .help("New Quick Chat (⌘N)")
      .accessibilityLabel("New Quick Chat")

      Button {
        onOpenInMainWindow(conversationID)
      } label: {
        Image(systemName: "pip.exit")
          .font(.system(size: 12.5, weight: .medium))
          .foregroundStyle(MacDesignTokens.Colors.textMuted)
      }
      .buttonStyle(MacIconButtonStyle())
      .help("Open in Main Window")
      .accessibilityLabel("Open in Main Window")

      overflowMenuButton

      Button {
        onClose()
      } label: {
        Image(systemName: "xmark")
          .font(.system(size: 11.5, weight: .semibold))
          .foregroundStyle(MacDesignTokens.Colors.textMuted)
      }
      .buttonStyle(MacIconButtonStyle())
      .help("Close Quick Chat (Esc)")
      .accessibilityLabel("Close Quick Chat")
    }
    .padding(.leading, 16)
    .padding(.trailing, 10)
    .frame(height: 40)
    .background {
      Rectangle()
        .fill(MacDesignTokens.Colors.surface.opacity(0.65))
        .contentShape(Rectangle())
        .gesture(WindowDragGesture())
        .allowsWindowActivationEvents(true)
    }
  }

  private var overflowMenuButton: some View {
    Button {
      showingOverflowPopover.toggle()
    } label: {
      Image(systemName: "ellipsis")
        .font(.system(size: 12.5, weight: .medium))
        .foregroundStyle(
          showingOverflowPopover
            ? MacDesignTokens.Colors.accent
            : MacDesignTokens.Colors.textMuted
        )
    }
    .buttonStyle(MacIconButtonStyle())
    .help("More actions")
    .accessibilityLabel("More actions")
    .popover(isPresented: $showingOverflowPopover, arrowEdge: .bottom) {
      MacThemedActionPopoverContainer(minWidth: 196, maxWidth: 230) {
        MacThemedPopoverActionRow(title: "Manage Prompts…", systemImage: "text.bubble") {
          runOverflowAction { onOpenSettings(.prompts) }
        }

        MacThemedPopoverActionRow(title: "Settings…", systemImage: "gearshape") {
          runOverflowAction { onOpenSettings(nil) }
        }

        MacThemedPopoverDivider()

        MacThemedPopoverActionRow(title: "Open in Main Window", systemImage: "pip.exit") {
          runOverflowAction { onOpenInMainWindow(conversationID) }
        }

        if conversationID != nil {
          MacThemedPopoverDivider()

          MacThemedPopoverActionRow(
            title: "Delete Conversation",
            systemImage: "trash",
            isDestructive: true
          ) {
            runOverflowAction { confirmDelete = true }
          }
          .disabled(isGenerating || quickChat.isSending)
        }
      }
      .presentationBackground(MacDesignTokens.Colors.surface)
    }
  }

  private func runOverflowAction(_ action: () -> Void) {
    showingOverflowPopover = false
    action()
  }

  private func applyPromptPreset(_ preset: ProjectPromptPreset) {
    if let conversationID {
      let current = chats.draft(for: conversationID)
      guard let merged = MacComposerSupport.mergedPromptText(
        current: current,
        presetPrompt: preset.prompt
      ) else { return }
      chats.setDraft(merged, conversationID: conversationID)
    } else {
      guard let merged = MacComposerSupport.mergedPromptText(
        current: quickChat.freshDraft,
        presetPrompt: preset.prompt
      ) else { return }
      quickChat.freshDraft = merged
    }
    quickChat.requestComposerFocus()
  }

  private func runAttachmentImport(
    _ operation: @escaping @MainActor () async -> [ChatAttachment]?
  ) {
    let sourceConversationID = conversationID
    quickChat.importingAttachmentCount += 1
    Task { @MainActor in
      defer {
        quickChat.importingAttachmentCount = max(0, quickChat.importingAttachmentCount - 1)
      }
      if let additions = await operation(), !additions.isEmpty {
        await quickChat.appendAttachments(
          additions,
          targetConversationID: sourceConversationID,
          appModel: model
        )
      }
    }
  }

  private func loadActiveConversationState() async {
    await quickChat.loadPendingAttachments(
      for: conversationID,
      pendingStore: model.pendingAttachmentStore
    )
    guard let conversationID else {
      preparedAnswers = [:]
      return
    }
    if let prepared = try? await chats.prepareConversation(conversationID) {
      if quickChat.conversationID == conversationID {
        preparedAnswers = prepared.answers
      }
    } else {
      await chats.loadConversation(conversationID)
    }
  }
}
