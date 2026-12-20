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
          let temporaryChats = model.temporaryQuickChats,
          let mcp = model.mcp,
          let workspace = model.workspace
        {
          MacQuickChatReadyView(
            model: model,
            quickChat: model.quickChat,
            preferences: model.preferences,
            providers: providers,
            chats: chats,
            temporaryChats: temporaryChats,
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
          .environment(model.quickChat.isTemporary ? temporaryChats : chats)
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
  @Bindable var temporaryChats: MacChatSessionModel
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
  @State private var isSavingTemporary = false
  @State private var preparedAnswers: [MacAnswerCacheKey: MacPreparedAnswer] = [:]
  @State private var voiceInterruptRequestID = 0

  private var activeChats: MacChatSessionModel {
    quickChat.isTemporary ? temporaryChats : chats
  }

  private var conversationID: ConversationID? {
    quickChat.conversationID
  }

  private var sessionScopeKey: String {
    "\(quickChat.isTemporary ? "temp" : "saved")::\(conversationID?.rawValue ?? MacQuickChatModel.freshAttachmentKey)"
  }

  private var activeConversation: ChatConversation? {
    activeChats.conversation(conversationID)
  }

  private var effectiveTarget: MacChatTarget? {
    quickChat.effectiveTarget(providers: providers, chats: activeChats)
  }

  private var headerTitle: String {
    let fallback = quickChat.isTemporary ? "Temporary Chat" : "Quick Chat"
    guard let conversationID else { return fallback }
    let title = activeChats.conversation(conversationID)?.title
      ?? activeChats.summary(conversationID)?.title
      ?? ""
    let trimmed = title.trimmingCharacters(in: .whitespacesAndNewlines)
    return trimmed.isEmpty || trimmed == "New Chat" ? fallback : trimmed
  }

  private var configurationIssue: MacChatConfigurationIssue? {
    guard let conversationID else { return nil }
    return activeChats.configurationIssue(for: conversationID)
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
    activeChats.isGenerating(conversationID)
  }

  private var canSaveTemporaryChat: Bool {
    quickChat.isTemporary
      && conversationID != nil
      && !isGenerating
      && !quickChat.isSending
      && !isSavingTemporary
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
          chats: activeChats,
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
          openProjects: { onOpenInMainWindow(quickChat.isTemporary ? nil : conversationID) },
          onInitialLayoutReady: {}
        )
        .id(sessionScopeKey)
        .environment(\.macPreparedAnswers, preparedAnswers)
        .environment(\.macTranscriptIsActive, true)
        .environment(\.macTranscriptFind, .empty)

        MacComposerView(
          providers: providers,
          chats: activeChats,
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
          showsWebSearch: true,
          webSearchOverride: conversationID == nil ? $quickChat.freshWebSearch : nil,
          draftOverride: conversationID == nil ? $quickChat.freshDraft : nil,
          targetOverride: conversationID == nil ? effectiveTarget : nil,
          onApplyTargetOverride: { newTarget in
            await quickChat.applyTarget(newTarget, providers: providers, chats: activeChats)
          },
          openGlobalPrompts: { onOpenSettings(.prompts) },
          voiceInterruptRequestID: voiceInterruptRequestID,
          registerVoiceCancelHandler: { handler in
            quickChat.cancelActiveVoiceInput = handler
          },
          manageProviders: { onOpenProvidersInMainWindow() },
          configureTools: { onOpenInMainWindow(quickChat.isTemporary ? nil : conversationID) },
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
          guard !quickChat.isSending, !isSavingTemporary else { return }
          Task { @MainActor in
            await quickChat.startNewQuickChat(
              pendingStore: model.pendingAttachmentStore,
              temporaryChats: temporaryChats
            )
          }
        }
        .keyboardShortcut("n", modifiers: .command)

        Button("") {
          guard let conversationID, isGenerating else { return }
          Task { @MainActor in
            await activeChats.stop(conversationID)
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
    .task(id: sessionScopeKey) {
      await loadActiveConversationState()
    }
    .onChange(of: activeChats.messages(for: conversationID).count) { _, _ in
      guard let conversationID else { return }
      Task { @MainActor in
        await quickChat.clearPersistedPendingAttachments(
          conversationID: conversationID,
          appModel: model
        )
      }
    }
    .onChange(of: chats.conversationSummaries.map(\.id)) { _, ids in
      Task { @MainActor in
        await quickChat.reconcileDeletedConversations(
          validIDs: ids,
          pendingStore: model.pendingAttachmentStore
        )
      }
    }
    .onChange(of: quickChat.isPanelVisible) { _, isVisible in
      if !isVisible {
        voiceInterruptRequestID += 1
      }
    }
    .onChange(of: chats.errorMessage) { _, message in
      presentErrorToastIfFocused(message, clearingIn: chats)
    }
    .onChange(of: temporaryChats.errorMessage) { _, message in
      presentErrorToastIfFocused(message, clearingIn: temporaryChats)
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
      HStack(spacing: 6) {
        Text(headerTitle)
          .font(.system(size: 13, weight: .semibold))
          .foregroundStyle(MacDesignTokens.Colors.textPrimary)
          .lineLimit(1)
          .truncationMode(.tail)

        if quickChat.isTemporary && conversationID != nil {
          temporaryBadge
        }
      }
      .allowsHitTesting(false)

      Spacer(minLength: 8)

      contextPrimaryHeaderButton

      Button {
        Task { @MainActor in
          await quickChat.startNewQuickChat(
            pendingStore: model.pendingAttachmentStore,
            temporaryChats: temporaryChats
          )
        }
      } label: {
        Image(systemName: "square.and.pencil")
          .font(.system(size: 12, weight: .medium))
          .foregroundStyle(MacDesignTokens.Colors.textMuted)
      }
      .buttonStyle(MacIconButtonStyle())
      .disabled(!canResetQuickChat || quickChat.isSending || isSavingTemporary)
      .help(quickChat.isTemporary ? "New Temporary Chat (⌘N)" : "New Quick Chat (⌘N)")
      .accessibilityLabel(quickChat.isTemporary ? "New Temporary Chat" : "New Quick Chat")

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

  private var temporaryBadge: some View {
    HStack(spacing: 3) {
      Image(systemName: "eye.slash")
        .font(.system(size: 9.5, weight: .semibold))
      Text("Temporary")
        .font(.system(size: 10.5, weight: .semibold))
    }
    .foregroundStyle(MacDesignTokens.Colors.accent)
    .padding(.horizontal, 6)
    .padding(.vertical, 2)
    .background(MacDesignTokens.Colors.accentSoft, in: Capsule())
    .fixedSize()
  }

  @ViewBuilder
  private var contextPrimaryHeaderButton: some View {
    if conversationID == nil {
      Button {
        Task { @MainActor in
          await quickChat.setTemporary(!quickChat.isTemporary, appModel: model)
        }
      } label: {
        Image(systemName: quickChat.isTemporary ? "eye.slash.fill" : "eye.slash")
          .font(.system(size: 12.5, weight: .medium))
          .foregroundStyle(
            quickChat.isTemporary
              ? MacDesignTokens.Colors.accent
              : MacDesignTokens.Colors.textMuted
          )
      }
      .buttonStyle(MacIconButtonStyle())
      .disabled(!quickChat.canToggleTemporary)
      .help(
        quickChat.isTemporary
          ? "Temporary Chat is on — click to save future chats to history"
          : "Temporary Chat — won't be saved to history, search, or backups"
      )
      .accessibilityLabel(
        quickChat.isTemporary ? "Turn off Temporary Chat" : "Turn on Temporary Chat"
      )
    } else if quickChat.isTemporary {
      Button {
        saveAndOpenInMainWindow()
      } label: {
        Image(systemName: "pip.exit")
          .font(.system(size: 12.5, weight: .medium))
          .foregroundStyle(MacDesignTokens.Colors.textMuted)
      }
      .buttonStyle(MacIconButtonStyle())
      .disabled(!canSaveTemporaryChat)
      .help("Save & Open in Main Window")
      .accessibilityLabel("Save and Open in Main Window")
    } else {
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
      MacThemedActionPopoverContainer(minWidth: 204, maxWidth: 238) {
        MacThemedPopoverActionRow(
          title: "Float Above Windows",
          systemImage: preferences.quickChatAlwaysOnTop ? "pin.fill" : "pin",
          iconTint: preferences.quickChatAlwaysOnTop ? MacDesignTokens.Colors.accent : nil,
          isSelected: preferences.quickChatAlwaysOnTop
        ) {
          runOverflowAction { onToggleAlwaysOnTop() }
        }

        MacThemedPopoverDivider()

        if quickChat.isTemporary && conversationID != nil {
          MacThemedPopoverActionRow(
            title: "Save to Chats",
            systemImage: "tray.and.arrow.down"
          ) {
            runOverflowAction { saveTemporaryChatInQuickChat() }
          }
          .disabled(!canSaveTemporaryChat)

          MacThemedPopoverDivider()
        } else if conversationID == nil {
          MacThemedPopoverActionRow(title: "Open Main Window", systemImage: "pip.exit") {
            runOverflowAction { onOpenInMainWindow(nil) }
          }

          MacThemedPopoverDivider()
        }

        MacThemedPopoverActionRow(title: "Manage Prompts…", systemImage: "text.bubble") {
          runOverflowAction { onOpenSettings(.prompts) }
        }

        MacThemedPopoverActionRow(title: "Settings…", systemImage: "gearshape") {
          runOverflowAction { onOpenSettings(nil) }
        }

        if conversationID != nil {
          MacThemedPopoverDivider()

          if quickChat.isTemporary {
            MacThemedPopoverActionRow(
              title: "Discard Temporary Chat",
              systemImage: "trash",
              isDestructive: true
            ) {
              runOverflowAction {
                Task { @MainActor in
                  await quickChat.deleteActiveConversation(appModel: model)
                }
              }
            }
            .disabled(isGenerating || quickChat.isSending || isSavingTemporary)
          } else {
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
      }
      .presentationBackground(MacDesignTokens.Colors.surface)
    }
  }

  private func runOverflowAction(_ action: () -> Void) {
    showingOverflowPopover = false
    action()
  }

  private func presentErrorToastIfFocused(
    _ message: String?,
    clearingIn session: MacChatSessionModel
  ) {
    guard let message, quickChat.isPanelVisible, NSApp.keyWindow is MacQuickChatPanel else {
      return
    }
    toastCenter.error(message)
    session.errorMessage = nil
  }

  private func saveTemporaryChatInQuickChat() {
    guard canSaveTemporaryChat else { return }
    isSavingTemporary = true
    Task { @MainActor in
      defer { isSavingTemporary = false }
      if await quickChat.saveTemporaryConversation(appModel: model) != nil {
        toastCenter.success("Saved to Chats")
      }
    }
  }

  private func saveAndOpenInMainWindow() {
    guard canSaveTemporaryChat else { return }
    isSavingTemporary = true
    Task { @MainActor in
      defer { isSavingTemporary = false }
      if let savedID = await quickChat.saveTemporaryConversation(appModel: model) {
        onOpenInMainWindow(savedID)
      }
    }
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
    let targetSession = activeChats
    let expectedScope = sessionScopeKey
    if let prepared = try? await targetSession.prepareConversation(conversationID) {
      if sessionScopeKey == expectedScope {
        preparedAnswers = prepared.answers
      }
    } else {
      await targetSession.loadConversation(conversationID)
    }
  }
}
