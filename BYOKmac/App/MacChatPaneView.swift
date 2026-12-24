import AppKit
import BYOKVoiceInput
import BYOKchatProviderCore
import MacAppFoundation
import Observation
import SwiftUI
import UniformTypeIdentifiers
import os

nonisolated enum MacConversationExportSupport {
  static func markdownFilename(for title: String?) -> String {
    let raw = title ?? "BYOKchat-conversation"
    var result = ""
    var previousWasDash = false
    for character in raw {
      if character.isLetter || character.isNumber || character == "_" {
        result.append(character)
        previousWasDash = false
      } else if !previousWasDash {
        result.append("-")
        previousWasDash = true
      }
    }
    let trimmed = result.trimmingCharacters(in: CharacterSet(charactersIn: "-"))
    return trimmed.isEmpty ? "BYOKchat-conversation" : trimmed
  }
}

nonisolated enum MacMessageExportSupport {
  static func filename(for message: ChatMessage, conversationTitle: String?) -> String {
    let suffix = message.role == .assistant ? "response" : "message"
    let trimmedTitle = conversationTitle?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
    if trimmedTitle.isEmpty || trimmedTitle == "New Chat" {
      return message.role == .assistant ? "assistant-response.md" : "message.md"
    }
    let stem = MacConversationExportSupport.markdownFilename(for: trimmedTitle)
    return "\(stem)-\(suffix).md"
  }
}

enum MacChatMessageWindowPolicy {
  static let initialVisibleCount = 30
  static let loadMoreBatchSize = 30
  static let searchContextAbove = 15

  /// Returns the tail slice of messages to mount in the transcript `List`,
  /// expanding automatically to include a navigation target with context.
  static func visibleRange(
    totalCount: Int,
    visibleCount: Int,
    targetMessageIndex: Int?
  ) -> Range<Int> {
    guard totalCount > 0 else { return 0..<0 }
    var start = max(0, totalCount - max(1, visibleCount))
    if let targetMessageIndex, targetMessageIndex >= 0, targetMessageIndex < totalCount {
      start = min(start, max(0, targetMessageIndex - searchContextAbove))
    }
    return start..<totalCount
  }
}

enum MacChatSwitchPresentationPolicy {
  /// Returns `true` when the loading skeleton should cover the transcript area.
  ///
  /// Persisted chats that are not yet retained and laid out show the skeleton
  /// immediately on selection and keep it visible until the new transcript has
  /// finished preparing, mounting, and positioning its initial scroll offset.
  /// Switching to New Chat (`nil`) or to an already-retained, laid-out chat
  /// skips the skeleton.
  static func shouldShowLoadingSkeleton(
    requestedConversationID: ConversationID?,
    retainedConversationIDs: Set<ConversationID>,
    revealedConversationIDs: Set<ConversationID>
  ) -> Bool {
    guard let requestedConversationID else { return false }
    return !(retainedConversationIDs.contains(requestedConversationID)
      && revealedConversationIDs.contains(requestedConversationID))
  }
}

struct MacChatPane: View {
  @Bindable var providers: MacProviderModel
  @Bindable var chats: MacChatSessionModel
  @Bindable var mcp: MacMCPModel
  let conversationID: ConversationID?
  let requestedConversationID: ConversationID?
  let summary: ChatConversation?
  let requestedSummary: ChatConversation?
  let retainedConversations: [MacPreparedConversation]
  let navigationTarget: MacTranscriptNavigationTarget?
  let composerFocusRequestID: Int
  var inChatFindRequestID: Int = 0
  var inChatFindNextRequestID: Int = 0
  var inChatFindPreviousRequestID: Int = 0
  let attachments: [ChatAttachment]
  let isSending: Bool
  let isImportingAttachments: Bool
  let sidebarVisible: Bool
  let toggleSidebar: () -> Void
  let isQuickChatVisible: Bool
  let quickChatShortcutLabel: String?
  let toggleQuickChat: () -> Void
  let manageProviders: () -> Void
  let configureTools: () -> Void
  let openChatSettings: () -> Void
  let openProjects: (ProjectID?) -> Void
  let openAnalytics: () -> Void
  let renameConversation: () -> Void
  let exportMarkdown: () -> Void
  let deleteConversation: () -> Void
  let startNewChat: () -> Void
  let focusComposer: () -> Void
  let runAttachmentImport: (@escaping @MainActor () async -> [ChatAttachment]?) -> Void
  let removeAttachment: (String) -> Void
  let send: (String, [ChatAttachment]) -> Void

  @Environment(MacWorkspaceModel.self) private var workspace
  @Environment(\.accessibilityReduceMotion) private var reduceMotion
  @State private var composerHeight: CGFloat = 0
  @State private var modalState = MacChatPaneModalState()
  @State private var showingTargetPopover = false
  @State private var revealedConversationIDs: Set<ConversationID> = []
  @State private var showingInChatFind = false
  @State private var inChatFindQuery = ""
  @State private var inChatFindIndex: MacTranscriptFindIndex = .empty
  @State private var inChatFindSearchTask: Task<Void, Never>?
  @State private var inChatFindSearchGeneration: UInt64 = 0
  @State private var activeFindMatchIndex = 0
  @State private var inChatFindFocusToken = 0
  @State private var findScrollTarget: MacTranscriptFindScrollTarget?

  private var retainedConversationIDs: Set<ConversationID> {
    Set(retainedConversations.compactMap(\.id))
  }

  private var showLoadingSkeleton: Bool {
    MacChatSwitchPresentationPolicy.shouldShowLoadingSkeleton(
      requestedConversationID: requestedConversationID,
      retainedConversationIDs: retainedConversationIDs,
      revealedConversationIDs: revealedConversationIDs
    )
  }

  private var transcriptBottomSpace: CGFloat {
    max(
      MacDesignTokens.Layout.composerReservedScrollSpace,
      composerHeight + MacDesignTokens.Layout.composerBottomMargin + 12
    )
  }

  private var activeConversation: ChatConversation? {
    chats.conversation(conversationID)
  }

  private var headerConversationID: ConversationID? {
    requestedConversationID
  }

  private var headerConversation: ChatConversation? {
    chats.conversation(headerConversationID)
  }

  private var title: String {
    let value = headerConversation?.title ?? requestedSummary?.title ?? ""
    return value.isEmpty ? "New Chat" : value
  }

  private var messageCount: Int? {
    headerConversation?.messages.count ?? requestedSummary?.messageCount
  }

  private var activeProject: ChatProject? {
    if let conversationID {
      return workspace.project(for: conversationID)
    }
    return workspace.project(chats.newChatProjectID)
  }

  private func advanceInChatFind(delta: Int, index: MacTranscriptFindIndex) {
    guard !index.matches.isEmpty else { return }
    let count = index.matches.count
    let base = min(max(activeFindMatchIndex, 0), count - 1)
    let next = ((base + delta) % count + count) % count
    let match = index.matches[next]
    let isSameMessage = findScrollTarget?.messageID == match.messageID
    let totalInMessage = index.countsByMessageID[match.messageID] ?? 1
    let anchor = MacTranscriptFindSupport.estimatedMessageAnchor(
      occurrenceInMessage: match.occurrenceInMessage,
      totalInMessage: totalInMessage
    )
    activeFindMatchIndex = next
    findScrollTarget = MacTranscriptFindScrollTarget(
      messageID: match.messageID,
      isSameMessage: isSameMessage,
      messageAnchor: anchor
    )
  }

  private func scheduleInChatFindSearch(
    for rawQuery: String,
    autoScrollToFirstMatch: Bool
  ) {
    inChatFindSearchTask?.cancel()
    inChatFindSearchTask = nil
    inChatFindSearchGeneration &+= 1
    let generation = inChatFindSearchGeneration
    let trimmed = rawQuery.trimmingCharacters(in: .whitespacesAndNewlines)

    guard showingInChatFind, !trimmed.isEmpty else {
      inChatFindIndex = .empty
      activeFindMatchIndex = 0
      findScrollTarget = nil
      return
    }

    let snapshot = (chats.conversation(conversationID)?.messages ?? []).map {
      chats.displayMessage($0)
    }
    let currentConversationID = conversationID

    inChatFindSearchTask = Task { @MainActor in
      let updated = await MacTranscriptFindSupport.searchAsync(query: trimmed, in: snapshot)
      guard !Task.isCancelled,
        inChatFindSearchGeneration == generation,
        showingInChatFind,
        conversationID == currentConversationID
      else { return }
      inChatFindSearchTask = nil
      inChatFindIndex = updated
      if autoScrollToFirstMatch {
        activeFindMatchIndex = 0
        if let first = updated.matches.first {
          let totalInMessage = updated.countsByMessageID[first.messageID] ?? 1
          let anchor = MacTranscriptFindSupport.estimatedMessageAnchor(
            occurrenceInMessage: first.occurrenceInMessage,
            totalInMessage: totalInMessage
          )
          findScrollTarget = MacTranscriptFindScrollTarget(
            messageID: first.messageID,
            isSameMessage: false,
            messageAnchor: anchor
          )
        } else {
          findScrollTarget = nil
        }
      } else if updated.matches.isEmpty {
        activeFindMatchIndex = 0
        findScrollTarget = nil
      } else {
        activeFindMatchIndex = min(max(activeFindMatchIndex, 0), updated.matches.count - 1)
      }
    }
  }

  private func closeInChatFind() {
    inChatFindSearchTask?.cancel()
    inChatFindSearchTask = nil
    inChatFindSearchGeneration &+= 1
    showingInChatFind = false
    inChatFindQuery = ""
    inChatFindIndex = .empty
    activeFindMatchIndex = 0
    findScrollTarget = nil
    focusComposer()
  }

  private var headerProject: ChatProject? {
    if let headerConversationID {
      return workspace.project(for: headerConversationID)
    }
    return workspace.project(chats.newChatProjectID)
  }

  private var headerEnabledToolCount: Int {
    let configuration: MCPChatToolConfiguration
    if let headerConversationID {
      configuration = mcp.chatConfiguration(for: headerConversationID)
    } else {
      configuration = mcp.effectiveDraftConfiguration(
        draft: chats.newChatMCPConfiguration,
        projectID: chats.newChatProjectID
      )
    }
    return mcp.activeToolCount(for: configuration)
  }

  private var canExportMarkdown: Bool {
    conversationID != nil && (messageCount ?? 0) > 0
  }

  private var configurationIssue: MacChatConfigurationIssue? {
    chats.configurationIssue(for: conversationID)
  }

  var body: some View {
    VStack(spacing: 0) {
      MacChatHeader(
        title: title,
        messageCount: messageCount,
        activeProject: headerProject,
        allProjects: workspace.projects,
        hasPersistedConversation: headerConversationID != nil,
        canExportMarkdown: canExportMarkdown,
        sidebarVisible: sidebarVisible,
        toggleSidebar: toggleSidebar,
        isQuickChatVisible: isQuickChatVisible,
        quickChatShortcutLabel: quickChatShortcutLabel,
        toggleQuickChat: toggleQuickChat,
        openFindInChat: {
          Task { @MainActor in
            await Task.yield()
            showingInChatFind = true
            inChatFindFocusToken &+= 1
          }
        },
        enabledToolCount: headerEnabledToolCount,
        openTools: configureTools,
        openChatSettings: openChatSettings,
        openProject: { openProjects(headerProject?.id) },
        assignProject: { projectID in
          guard let targetConversationID = headerConversationID else { return }
          Task { @MainActor in
            if await workspace.assignConversation(targetConversationID, to: projectID) {
              await mcp.reloadFromStorage()
            } else if let error = workspace.consumeErrorMessage() {
              chats.errorMessage = error
            }
          }
        },
        openAnalytics: openAnalytics,
        renameConversation: renameConversation,
        exportMarkdown: exportMarkdown,
        deleteConversation: deleteConversation
      )
      .animation(reduceMotion ? nil : .easeOut(duration: 0.16), value: headerConversationID)
      .zIndex(1)

      let findIndex = showingInChatFind ? inChatFindIndex : .empty
      let clampedFindIndex: Int? = findIndex.matches.isEmpty
        ? nil
        : min(max(activeFindMatchIndex, 0), findIndex.matches.count - 1)
      let activeFindMatch = clampedFindIndex.map { findIndex.matches[$0] }
      let findContext = MacTranscriptFindContext(
        query: findIndex.query,
        activeMessageID: activeFindMatch?.messageID,
        activeOccurrenceInMessage: activeFindMatch?.occurrenceInMessage,
        scrollToken: findScrollTarget?.token,
        scrollDelayMilliseconds: 90,
        bottomInset: transcriptBottomSpace
      )

      ZStack(alignment: .bottom) {
        ZStack(alignment: .topTrailing) {
          ForEach(retainedConversations) { retained in
            let isCurrent = retained.id == conversationID
            let isVisible = isCurrent && !showLoadingSkeleton
            MacNativeTranscriptView(
              providers: providers,
              chats: chats,
              mcp: mcp,
              conversationID: retained.id,
              initialConversation: retained.conversation,
              activeProject: isCurrent ? activeProject : nil,
              bottomSpace: transcriptBottomSpace,
              isActive: isCurrent,
              navigationTarget: navigationTarget,
              findScrollTarget: isCurrent ? findScrollTarget : nil,
              chooseTarget: { showingTargetPopover = true },
              manageProviders: manageProviders,
              openProjects: { openProjects(activeProject?.id) },
              openAnalytics: openAnalytics,
              onInitialLayoutReady: {
                if let id = retained.id {
                  revealedConversationIDs.insert(id)
                }
              }
            )
            .environment(\.macTranscriptFind, isCurrent ? findContext : .empty)
            .opacity(isVisible ? 1 : 0)
            .allowsHitTesting(isVisible)
            .accessibilityHidden(!isVisible)
            .disabled(!isCurrent)
            .zIndex(isCurrent ? 1 : 0)
          }

          if showingInChatFind {
            MacTranscriptFindBar(
              query: $inChatFindQuery,
              committedQuery: findIndex.query,
              focusToken: inChatFindFocusToken,
              matchIndex: clampedFindIndex,
              totalMatches: findIndex.totalMatches,
              onNext: { advanceInChatFind(delta: 1, index: findIndex) },
              onPrevious: { advanceInChatFind(delta: -1, index: findIndex) },
              onClose: { closeInChatFind() }
            )
            .padding(.top, 12)
            .padding(.trailing, 18)
            .transition(.move(edge: .top).combined(with: .opacity))
            .zIndex(3)
          }

          ZStack {
            if showLoadingSkeleton {
              MacTranscriptSkeletonView(bottomSpace: transcriptBottomSpace)
                .transition(
                  reduceMotion
                    ? .identity
                    : .asymmetric(
                      insertion: .identity,
                      removal: .opacity
                    )
                )
            }
          }
          .allowsHitTesting(false)
          .animation(
            reduceMotion ? nil : .easeOut(duration: 0.14),
            value: showLoadingSkeleton
          )
          .zIndex(2)
        }
        .onChange(of: retainedConversations.map(\.id)) { _, ids in
          revealedConversationIDs.formIntersection(Set(ids.compactMap { $0 }))
        }
        .onChange(of: inChatFindRequestID) { _, _ in
          showingInChatFind = true
          inChatFindFocusToken &+= 1
        }
        .onChange(of: inChatFindNextRequestID) { _, _ in
          guard showingInChatFind else { return }
          advanceInChatFind(delta: 1, index: findIndex)
        }
        .onChange(of: inChatFindPreviousRequestID) { _, _ in
          guard showingInChatFind else { return }
          advanceInChatFind(delta: -1, index: findIndex)
        }
        .onChange(of: inChatFindQuery) { _, updatedQuery in
          scheduleInChatFindSearch(for: updatedQuery, autoScrollToFirstMatch: true)
        }
        .onChange(of: activeConversation?.messages.count) { _, _ in
          if showingInChatFind, !inChatFindQuery.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            scheduleInChatFindSearch(for: inChatFindQuery, autoScrollToFirstMatch: false)
          }
        }
        .onChange(of: conversationID) { _, _ in
          if showingInChatFind {
            activeFindMatchIndex = 0
            findScrollTarget = nil
            scheduleInChatFindSearch(for: inChatFindQuery, autoScrollToFirstMatch: false)
          }
        }
        .onChange(of: providers.preferredTarget()) { oldTarget, newTarget in
          guard oldTarget == nil,
            newTarget != nil,
            let conversationID,
            let activeConversation = chats.conversation(conversationID) ?? chats.summary(conversationID),
            StarterPreviewTarget.isStarterConversation(activeConversation)
          else { return }
          Task { @MainActor in
            _ = await chats.migrateStarterConversationToPreferredProvider(conversationID)
          }
        }

        MacComposerView(
          providers: providers,
          chats: chats,
          mcp: mcp,
          conversationID: conversationID,
          hasConfigurationIssue: configurationIssue != nil,
          focusRequestID: composerFocusRequestID,
          attachments: attachments,
          isSending: isSending,
          isImportingAttachments: isImportingAttachments,
          showingTargetPopover: $showingTargetPopover,
          manageProviders: manageProviders,
          configureTools: configureTools,
          runAttachmentImport: runAttachmentImport,
          removeAttachment: removeAttachment,
          send: send
        )
        .frame(maxWidth: MacDesignTokens.Layout.composerMaximumWidth)
        .onGeometryChange(for: CGFloat.self) { geometry in
          geometry.size.height
        } action: { height in
          composerHeight = height
        }
        .padding(.horizontal, MacDesignTokens.Spacing.large)
        .padding(.bottom, MacDesignTokens.Layout.composerBottomMargin)
      }
      .frame(maxWidth: .infinity, maxHeight: .infinity)
      .clipped()
    }
    .background(MacDesignTokens.Colors.canvas)
    .background {
      MacChatPromptsSheetHost(
        modalState: modalState,
        workspace: workspace,
        activeProject: activeProject,
        openProjects: openProjects,
        applyPromptPreset: applyPromptPreset
      )
    }
  }

  private func applyPromptPreset(_ preset: ProjectPromptPreset) {
    let current = chats.draft(for: conversationID)
    guard let merged = MacComposerSupport.mergedPromptText(
      current: current,
      presetPrompt: preset.prompt
    ) else { return }
    chats.setDraft(merged, conversationID: conversationID)
    focusComposer()
  }
}

@MainActor
@Observable
private final class MacChatPaneModalState {
  var showingPromptsPicker = false
}

@MainActor
private struct MacChatPromptsSheetHost: View {
  @Bindable var modalState: MacChatPaneModalState
  let workspace: MacWorkspaceModel
  let activeProject: ChatProject?
  let openProjects: (ProjectID?) -> Void
  let applyPromptPreset: (ProjectPromptPreset) -> Void

  @Environment(MacPreferencesModel.self) private var preferences
  @Environment(MacSettingsRouter.self) private var settingsRouter
  @Environment(\.openSettings) private var openSettings

  var body: some View {
    Color.clear
      .allowsHitTesting(false)
      .accessibilityHidden(true)
      .sheet(isPresented: $modalState.showingPromptsPicker) {
        MacChatPromptsPickerSheet(
          activeProject: activeProject,
          allProjects: workspace.projects,
          globalPrompts: preferences.globalPromptPresets,
          openGlobalPrompts: {
            modalState.showingPromptsPicker = false
            settingsRouter.request(.ai, aiSheet: .prompts)
            openSettings()
          },
          openProjects: {
            modalState.showingPromptsPicker = false
            openProjects(activeProject?.id)
          },
          applyPreset: { preset in
            modalState.showingPromptsPicker = false
            applyPromptPreset(preset)
          }
        )
      }
  }
}

private struct MacChatHeader: View {
  let title: String
  let messageCount: Int?
  let activeProject: ChatProject?
  let allProjects: [ChatProject]
  let hasPersistedConversation: Bool
  let canExportMarkdown: Bool
  let sidebarVisible: Bool
  let toggleSidebar: () -> Void
  let isQuickChatVisible: Bool
  let quickChatShortcutLabel: String?
  let toggleQuickChat: () -> Void
  let openFindInChat: () -> Void
  let enabledToolCount: Int
  let openTools: () -> Void
  let openChatSettings: () -> Void
  let openProject: () -> Void
  let assignProject: (ProjectID?) -> Void
  let openAnalytics: () -> Void
  let renameConversation: () -> Void
  let exportMarkdown: () -> Void
  let deleteConversation: () -> Void

  @State private var showingOverflowPopover = false
  @State private var showingProjectPicker = false

  private var otherProjects: [ChatProject] {
    allProjects.filter { $0.id != activeProject?.id }
  }

  private var quickChatTooltip: String {
    let base: String
    if isQuickChatVisible {
      base = "Hide Floating Quick Chat"
    } else if hasPersistedConversation {
      base = "Float This Chat in Quick Chat"
    } else {
      base = "Open Floating Quick Chat"
    }
    if let quickChatShortcutLabel, !quickChatShortcutLabel.isEmpty {
      return "\(base) (\(quickChatShortcutLabel))"
    }
    return base
  }

  var body: some View {
    HStack(spacing: 10) {
      if !sidebarVisible {
        Color.clear
          .frame(width: MacDesignTokens.Layout.titlebarTrafficLightReserve)
          .allowsHitTesting(false)
      }

      Button(action: toggleSidebar) {
        Image(systemName: "sidebar.left")
          .font(.system(size: 13, weight: .medium))
          .foregroundStyle(.secondary)
      }
      .buttonStyle(MacIconButtonStyle())
      .help(sidebarVisible ? "Hide Sidebar" : "Show Sidebar")
      .accessibilityLabel(sidebarVisible ? "Hide sidebar" : "Show sidebar")

      MacCappedWidthLayout(maxWidth: 260) {
        Text(title)
          .font(.system(size: 13, weight: .semibold))
          .foregroundStyle(MacDesignTokens.Colors.textPrimary)
          .lineLimit(1)
          .truncationMode(.tail)
      }
      .help(title)

      if let activeProject {
        MacChatProjectBadgeButton(project: activeProject, action: openProject)
      }

      overflowMenu

      Color.clear
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .contentShape(Rectangle())
        .gesture(WindowDragGesture())
        .allowsWindowActivationEvents(true)

      Button(action: toggleQuickChat) {
        Image(systemName: isQuickChatVisible ? "pip.exit" : "pip.enter")
          .font(.system(size: 13, weight: .medium))
          .foregroundStyle(
            isQuickChatVisible
              ? MacDesignTokens.Colors.accent
              : MacDesignTokens.Colors.textMuted
          )
      }
      .buttonStyle(MacIconButtonStyle())
      .help(quickChatTooltip)
      .accessibilityLabel(isQuickChatVisible ? "Hide Floating Quick Chat" : "Open Floating Quick Chat")

      MacProHeaderButton()
        .fixedSize()
    }
    .padding(.horizontal, MacDesignTokens.Spacing.compact)
    .frame(height: MacDesignTokens.Layout.titlebarHeight)
    .background {
      ZStack {
        Color(nsColor: .windowBackgroundColor)
        MacDesignTokens.Colors.canvas
        MacDesignTokens.Colors.surface
      }
    }
    .overlay(alignment: .bottom) {
      Rectangle()
        .fill(MacDesignTokens.Colors.separator.opacity(0.75))
        .frame(height: 1)
    }
  }

  private var overflowMenu: some View {
    MacChatHeaderOverflowButton(isPresented: showingOverflowPopover) {
      showingOverflowPopover.toggle()
    }
    .popover(isPresented: $showingOverflowPopover, arrowEdge: .bottom) {
      overflowPopoverContent
        .presentationBackground(MacDesignTokens.Colors.surface)
    }
    .onChange(of: showingOverflowPopover) { _, isPresented in
      if !isPresented {
        showingProjectPicker = false
      }
    }
  }

  private var overflowPopoverContent: some View {
    MacThemedActionPopoverContainer(minWidth: 224, maxWidth: 264) {
      if showingProjectPicker {
        projectPickerPopoverContent
      } else {
        mainOverflowPopoverContent
      }
    }
  }

  @ViewBuilder
  private var mainOverflowPopoverContent: some View {
    MacThemedPopoverActionRow(title: "Find in Chat", systemImage: "magnifyingglass") {
      runPopoverAction(openFindInChat)
    }
    .disabled((messageCount ?? 0) == 0)

    MacThemedPopoverActionRow(
      title: enabledToolCount > 0 ? "Tools · \(enabledToolCount)" : "Tools",
      systemImage: "wrench.and.screwdriver"
    ) {
      runPopoverAction(openTools)
    }

    MacThemedPopoverActionRow(title: "Chat Settings", systemImage: "slider.horizontal.3") {
      runPopoverAction(openChatSettings)
    }
    if activeProject != nil {
      MacThemedPopoverActionRow(title: "Project Settings", systemImage: "folder.badge.gearshape") {
        runPopoverAction(openProject)
      }
    }

    MacThemedPopoverDivider()

    if hasPersistedConversation && (activeProject != nil || !allProjects.isEmpty) {
      if let activeProject {
        MacThemedPopoverActionRow(
          title: "Remove from \(activeProject.name)",
          systemImage: "folder.badge.minus"
        ) {
          runPopoverAction { assignProject(nil) }
        }
        if !otherProjects.isEmpty {
          MacThemedPopoverActionRow(
            title: "Move to Project",
            systemImage: "folder.badge.plus",
            showsDisclosureChevron: true
          ) {
            showingProjectPicker = true
          }
        }
      } else if !allProjects.isEmpty {
        MacThemedPopoverActionRow(
          title: "Add to Project",
          systemImage: "folder.badge.plus",
          showsDisclosureChevron: true
        ) {
          showingProjectPicker = true
        }
      }
    }

    MacThemedPopoverActionRow(title: "Rename", systemImage: "pencil") {
      runPopoverAction(renameConversation)
    }
    .disabled(!hasPersistedConversation)

    MacThemedPopoverActionRow(title: "Chat Usage & Analytics", systemImage: "chart.bar.xaxis") {
      runPopoverAction(openAnalytics)
    }

    MacThemedPopoverActionRow(title: "Export as Markdown", systemImage: "square.and.arrow.up") {
      runPopoverAction(exportMarkdown)
    }
    .disabled(!canExportMarkdown)

    MacThemedPopoverDivider()

    MacThemedPopoverActionRow(
      title: "Delete",
      systemImage: "trash",
      isDestructive: true
    ) {
      runPopoverAction(deleteConversation)
    }
    .disabled(!hasPersistedConversation)
  }

  @ViewBuilder
  private var projectPickerPopoverContent: some View {
    let destinations = activeProject == nil ? allProjects : otherProjects
    let rows = VStack(alignment: .leading, spacing: 2) {
      ForEach(destinations) { project in
        let accent = MacProjectAccentOption(rawValue: project.accentID)?.color ?? .blue
        MacThemedPopoverActionRow(
          title: project.name,
          systemImage: project.symbolName,
          iconTint: accent
        ) {
          runPopoverAction { assignProject(project.id) }
        }
      }
    }

    MacThemedPopoverActionRow(
      title: activeProject == nil ? "Add to Project" : "Move to Project",
      systemImage: "chevron.left"
    ) {
      showingProjectPicker = false
    }

    MacThemedPopoverDivider()

    if destinations.count > 7 {
      ScrollView {
        rows
      }
      .frame(height: 220)
    } else {
      rows
    }
  }

  private func runPopoverAction(_ action: () -> Void) {
    showingOverflowPopover = false
    action()
  }
}

private struct MacChatProjectBadgeButton: View {
  let project: ChatProject
  let action: () -> Void

  @State private var isHovered = false

  var body: some View {
    let accent = MacProjectAccentOption(rawValue: project.accentID)?.color ?? .blue
    MacCappedWidthLayout(maxWidth: 160) {
      Button(action: action) {
        HStack(spacing: 5) {
          Image(systemName: project.symbolName)
            .font(.system(size: 9.5, weight: .semibold))
            .foregroundStyle(accent)
            .frame(width: 16, height: 16)
            .background(
              accent.opacity(isHovered ? 0.22 : 0.14),
              in: RoundedRectangle(cornerRadius: 4, style: .continuous)
            )
          Text(project.name)
            .font(.system(size: 11.5, weight: .medium))
            .foregroundStyle(MacDesignTokens.Colors.textPrimary)
            .lineLimit(1)
            .truncationMode(.tail)
        }
        .padding(.leading, 5)
        .padding(.trailing, 9)
        .frame(height: MacDesignTokens.Control.compactButtonHeight)
        .background(
          isHovered ? MacDesignTokens.Colors.surface : MacDesignTokens.Colors.canvas,
          in: Capsule()
        )
        .overlay {
          Capsule()
            .stroke(
              isHovered
                ? accent.opacity(0.45)
                : MacDesignTokens.Colors.separator.opacity(0.85),
              lineWidth: 0.75
            )
        }
        .contentShape(Capsule())
      }
      .buttonStyle(.plain)
      .onHover { isHovered = $0 }
      .animation(.easeOut(duration: MacDesignTokens.Control.interactionDuration), value: isHovered)
      .help("Open \(project.name) in Projects")
      .accessibilityLabel("Project \(project.name)")
    }
  }
}

private struct MacChatHeaderOverflowButton: View {
  let isPresented: Bool
  let action: () -> Void

  @State private var isHovered = false

  private var isActive: Bool { isHovered || isPresented }

  var body: some View {
    Button(action: action) {
      Image(systemName: "ellipsis")
        .font(.system(size: 12, weight: .medium))
        .foregroundStyle(
          isActive
            ? MacDesignTokens.Colors.textPrimary
            : MacDesignTokens.Colors.textMuted
        )
        .frame(
          width: MacDesignTokens.Control.compactButtonHeight,
          height: MacDesignTokens.Control.compactButtonHeight
        )
        .background(
          isActive ? MacDesignTokens.Colors.surface : MacDesignTokens.Colors.canvas,
          in: Circle()
        )
        .overlay {
          Circle()
            .stroke(
              isActive
                ? MacDesignTokens.Colors.accent.opacity(0.45)
                : MacDesignTokens.Colors.separator.opacity(0.85),
              lineWidth: 0.75
            )
        }
        .contentShape(Circle())
    }
    .buttonStyle(.plain)
    .onHover { isHovered = $0 }
    .animation(
      .easeOut(duration: MacDesignTokens.Control.interactionDuration),
      value: isActive
    )
    .help("Chat options")
    .accessibilityLabel("Chat options")
  }
}

/// Constrains a child to `maxWidth` while hugging its intrinsic width when narrower.
private struct MacCappedWidthLayout: Layout {
  let maxWidth: CGFloat

  func sizeThatFits(
    proposal: ProposedViewSize,
    subviews: Subviews,
    cache: inout ()
  ) -> CGSize {
    guard let child = subviews.first else { return .zero }
    let cappedWidth = min(proposal.width ?? maxWidth, maxWidth)
    return child.sizeThatFits(
      ProposedViewSize(width: cappedWidth, height: proposal.height)
    )
  }

  func placeSubviews(
    in bounds: CGRect,
    proposal: ProposedViewSize,
    subviews: Subviews,
    cache: inout ()
  ) {
    guard let child = subviews.first else { return }
    child.place(
      at: bounds.origin,
      proposal: ProposedViewSize(width: bounds.width, height: bounds.height)
    )
  }
}

struct MacConversationBanner: Identifiable {
  struct Action: Identifiable {
    let id: String
    let title: String
    let handler: () -> Void

    init(id: String? = nil, title: String, handler: @escaping () -> Void) {
      self.id = id ?? title
      self.title = title
      self.handler = handler
    }
  }

  let id: String
  let title: String
  let description: String
  let actions: [Action]
  let onDismiss: (() -> Void)?

  init(
    id: String,
    title: String,
    description: String,
    actions: [Action] = [],
    onDismiss: (() -> Void)? = nil
  ) {
    self.id = id
    self.title = title
    self.description = description
    self.actions = actions
    self.onDismiss = onDismiss
  }
}

private struct MacBannerPillButtonStyle: ButtonStyle {
  let isPrimary: Bool

  func makeBody(configuration: Configuration) -> some View {
    MacBannerPillButtonBody(
      label: configuration.label,
      isPressed: configuration.isPressed,
      isPrimary: isPrimary
    )
  }
}

private struct MacBannerPillButtonBody<Label: View>: View {
  let label: Label
  let isPressed: Bool
  let isPrimary: Bool

  @Environment(\.isEnabled) private var isEnabled
  @State private var isHovered = false

  private var activeHover: Bool { isEnabled && isHovered }
  private var activePress: Bool { isEnabled && isPressed }

  var body: some View {
    let shape = Capsule()
    label
      .font(.system(size: 12, weight: isPrimary ? .semibold : .medium))
      .lineLimit(1)
      .padding(.horizontal, 12)
      .frame(height: 28)
      .foregroundStyle(isPrimary ? Color.white : MacDesignTokens.Colors.textPrimary)
      .background(background, in: shape)
      .overlay {
        if !isPrimary {
          shape.stroke(
            MacDesignTokens.Colors.separator.opacity(activeHover ? 1 : 0.8),
            lineWidth: 0.75
          )
        }
      }
      .scaleEffect(activePress ? 0.98 : 1)
      .contentShape(shape)
      .opacity(isEnabled ? 1 : MacDesignTokens.Control.disabledOpacity)
      .focusEffectDisabled(false)
      .onHover { isHovered = $0 }
      .animation(
        .easeOut(duration: MacDesignTokens.Control.interactionDuration),
        value: isHovered
      )
      .animation(
        .easeOut(duration: MacDesignTokens.Control.interactionDuration),
        value: isPressed
      )
  }

  private var background: Color {
    if isPrimary {
      MacDesignTokens.Colors.accent.opacity(activePress ? 0.82 : activeHover ? 0.90 : 1.0)
    } else {
      Color.primary.opacity(activePress ? 0.11 : activeHover ? 0.075 : 0.045)
    }
  }
}

private struct MacBannerIconControlButton: View {
  let systemImage: String
  let helpText: String
  let accessibilityLabel: String
  let isDisabled: Bool
  let action: () -> Void

  @State private var isHovered = false

  var body: some View {
    Button(action: action) {
      Image(systemName: systemImage)
        .font(.system(size: 10.5, weight: .semibold))
        .foregroundStyle(
          isHovered && !isDisabled
            ? MacDesignTokens.Colors.textPrimary
            : MacDesignTokens.Colors.textMuted
        )
        .frame(width: 22, height: 22)
        .background(
          Color.primary.opacity(isHovered && !isDisabled ? MacDesignTokens.Control.hoverOpacity : 0),
          in: RoundedRectangle(cornerRadius: 6, style: .continuous)
        )
        .contentShape(Rectangle())
    }
    .buttonStyle(.plain)
    .disabled(isDisabled)
    .opacity(isDisabled ? 0.3 : 1)
    .onHover { isHovered = $0 }
    .help(helpText)
    .accessibilityLabel(accessibilityLabel)
  }
}

/// Subtle, borderless conversation banner attached below the last message.
/// Supports multiple prioritized notices in a single slot via a compact `1 / N` switcher.
struct MacBottomBannerView: View {
  let banners: [MacConversationBanner]

  @Environment(\.accessibilityReduceMotion) private var reduceMotion
  @State private var selectedID: String?

  private var resolvedIndex: Int {
    guard !banners.isEmpty else { return 0 }
    if let selectedID, let index = banners.firstIndex(where: { $0.id == selectedID }) {
      return index
    }
    return 0
  }

  var body: some View {
    if !banners.isEmpty {
      let index = resolvedIndex
      let banner = banners[index]

      VStack(alignment: .leading, spacing: 0) {
        Rectangle()
          .fill(MacDesignTokens.Colors.separator.opacity(0.75))
          .frame(height: 0.5)
          .padding(.bottom, 14)

        VStack(alignment: .leading, spacing: 4) {
          HStack(alignment: .center, spacing: 8) {
            Text(banner.title)
              .font(.system(size: 13.5, weight: .semibold))
              .foregroundStyle(MacDesignTokens.Colors.textPrimary)
              .lineLimit(2)

            Spacer(minLength: 8)

            if banners.count > 1 {
              pagerControls(index: index)
            }

            if let onDismiss = banner.onDismiss {
              MacBannerIconControlButton(
                systemImage: "xmark",
                helpText: "Dismiss",
                accessibilityLabel: "Dismiss notice",
                isDisabled: false,
                action: onDismiss
              )
            }
          }

          Text(banner.description)
            .font(.system(size: 12.5))
            .foregroundStyle(MacDesignTokens.Colors.textMuted)
            .lineSpacing(2)
            .fixedSize(horizontal: false, vertical: true)
        }

        if !banner.actions.isEmpty {
          ScrollView(.horizontal, showsIndicators: false) {
            HStack(alignment: .center, spacing: 8) {
              ForEach(Array(banner.actions.enumerated()), id: \.element.id) { offset, action in
                Button(action.title, action: action.handler)
                  .buttonStyle(MacBannerPillButtonStyle(isPrimary: offset == 0))
                  .fixedSize(horizontal: true, vertical: false)
              }
            }
            .padding(.vertical, 2)
          }
          .padding(.top, 10)
        }
      }
      .frame(maxWidth: .infinity, alignment: .leading)
      .animation(reduceMotion ? nil : .easeInOut(duration: 0.16), value: banner.id)
      .onChange(of: banners.map(\.id)) { _, ids in
        if let selectedID, !ids.contains(selectedID) {
          self.selectedID = ids.first
        }
      }
      .accessibilityElement(children: .contain)
    }
  }

  private func pagerControls(index: Int) -> some View {
    let canGoPrevious = index > 0
    let canGoNext = index + 1 < banners.count

    return HStack(spacing: 2) {
      Text("\(index + 1) / \(banners.count)")
        .font(.system(size: 11.5, weight: .medium).monospacedDigit())
        .foregroundStyle(MacDesignTokens.Colors.textMuted)
        .padding(.trailing, 3)

      MacBannerIconControlButton(
        systemImage: "chevron.left",
        helpText: "Previous notice",
        accessibilityLabel: "Previous notice",
        isDisabled: !canGoPrevious
      ) {
        guard canGoPrevious else { return }
        selectedID = banners[index - 1].id
      }

      MacBannerIconControlButton(
        systemImage: "chevron.right",
        helpText: "Next notice",
        accessibilityLabel: "Next notice",
        isDisabled: !canGoNext
      ) {
        guard canGoNext else { return }
        selectedID = banners[index + 1].id
      }
    }
  }
}

private struct MacChatPromptsPickerSheet: View {
  let activeProject: ChatProject?
  let allProjects: [ChatProject]
  let globalPrompts: [ProjectPromptPreset]
  let openGlobalPrompts: () -> Void
  let openProjects: () -> Void
  let applyPreset: (ProjectPromptPreset) -> Void

  @Environment(\.dismiss) private var dismiss
  @State private var searchText = ""

  private var trimmedQuery: String {
    searchText.trimmingCharacters(in: .whitespacesAndNewlines)
  }

  private var hasAnyPrompts: Bool {
    !globalPrompts.isEmpty || !allProjects.allSatisfy({ $0.projectPromptPresets.isEmpty })
  }

  private var groups: [PromptPresetPickerGroup] {
    GlobalPromptPresetPolicy.pickerGroups(
      activeProject: activeProject,
      allProjects: allProjects,
      globalPrompts: globalPrompts,
      query: searchText
    )
  }

  var body: some View {
    VStack(spacing: 0) {
      HStack {
        VStack(alignment: .leading, spacing: 2) {
          Text("Prompts")
            .font(.headline)
          Text(
            activeProject != nil
              ? "Insert a global or project prompt into the composer"
              : "Insert a reusable prompt into the composer"
          )
          .font(.caption)
          .foregroundStyle(MacDesignTokens.Colors.textMuted)
        }
        Spacer()
        Button("Manage Prompts…", action: openGlobalPrompts)
          .buttonStyle(MacActionButtonStyle(.secondary))
        Button("Close") { dismiss() }
          .buttonStyle(MacActionButtonStyle(.secondary))
          .keyboardShortcut(.cancelAction)
      }
      .padding(16)

      Divider()

      if hasAnyPrompts {
        HStack(spacing: 8) {
          Image(systemName: "magnifyingglass")
            .foregroundStyle(.secondary)
          TextField("Search prompts", text: $searchText)
            .textFieldStyle(.plain)
          if !searchText.isEmpty {
            Button {
              searchText = ""
            } label: {
              Image(systemName: "xmark.circle.fill")
                .foregroundStyle(.tertiary)
            }
            .buttonStyle(.plain)
          }
        }
        .padding(.horizontal, 14)
        .frame(height: 36)
        .background(MacDesignTokens.Colors.surface.opacity(0.6))

        Divider()
      }

      if groups.isEmpty {
        ContentUnavailableView {
          Label(
            trimmedQuery.isEmpty ? "No Reusable Prompts" : "No Matching Prompts",
            systemImage: trimmedQuery.isEmpty ? "text.bubble" : "magnifyingglass"
          )
        } description: {
          Text(
            trimmedQuery.isEmpty
              ? "Save global prompts in Settings or project prompts inside any project to quickly insert them into chats."
              : "Try a different search term."
          )
        } actions: {
          if trimmedQuery.isEmpty {
            HStack(spacing: 8) {
              Button("Add Global Prompt", action: openGlobalPrompts)
                .buttonStyle(MacActionButtonStyle(.primary))
              Button("Open Projects", action: openProjects)
                .buttonStyle(MacActionButtonStyle(.secondary))
            }
          }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
      } else {
        ScrollView {
          LazyVStack(alignment: .leading, spacing: 14) {
            ForEach(groups) { group in
              VStack(alignment: .leading, spacing: 8) {
                groupHeader(group)

                ForEach(group.presets) { preset in
                  MacHoverablePromptCard(
                    title: preset.name,
                    prompt: preset.prompt,
                    titleSize: 13,
                    promptLineLimit: 3,
                    padding: 12
                  ) {
                    applyPreset(preset)
                  }
                }
              }
            }
          }
          .padding(16)
        }
      }
    }
    .frame(
      width: MacDesignTokens.Sheet.standardWidth,
      height: MacDesignTokens.Sheet.standardHeight
    )
    .background(MacDesignTokens.Colors.canvas)
  }

  @ViewBuilder
  private func groupHeader(_ group: PromptPresetPickerGroup) -> some View {
    switch group {
    case .global:
      HStack(spacing: 6) {
        Image(systemName: "globe")
          .font(.caption.weight(.semibold))
          .foregroundStyle(MacDesignTokens.Colors.accent)
        Text("Global")
          .font(.caption.weight(.semibold))
          .foregroundStyle(MacDesignTokens.Colors.textMuted)
        Spacer()
        Button("Manage", action: openGlobalPrompts)
          .buttonStyle(.link)
          .font(.caption)
      }
    case .project(let project, _):
      HStack(spacing: 6) {
        let accent = MacProjectAccentOption(rawValue: project.accentID)?.color ?? .blue
        Image(systemName: project.symbolName)
          .font(.caption.weight(.semibold))
          .foregroundStyle(accent)
        Text(project.name)
          .font(.caption.weight(.semibold))
          .foregroundStyle(MacDesignTokens.Colors.textMuted)
        if project.id == activeProject?.id {
          Text("Current Project")
            .font(.caption2.weight(.medium))
            .foregroundStyle(MacDesignTokens.Colors.accent)
            .padding(.horizontal, 6)
            .padding(.vertical, 2)
            .background(MacDesignTokens.Colors.accentSoft, in: Capsule())
        }
        Spacer()
        Button("Manage", action: openProjects)
          .buttonStyle(.link)
          .font(.caption)
      }
    }
  }
}

private struct MacHoverablePromptCard: View {
  let title: String
  let prompt: String
  let titleSize: CGFloat
  let promptLineLimit: Int
  let padding: CGFloat
  let action: () -> Void

  @State private var isHovered = false

  var body: some View {
    let shape = RoundedRectangle(cornerRadius: 10, style: .continuous)
    Button(action: action) {
      VStack(alignment: .leading, spacing: 4) {
        Text(title)
          .font(.system(size: titleSize, weight: .semibold))
          .foregroundStyle(MacDesignTokens.Colors.textPrimary)
          .lineLimit(1)
        Text(prompt)
          .font(.caption)
          .foregroundStyle(MacDesignTokens.Colors.textMuted)
          .lineLimit(promptLineLimit)
          .multilineTextAlignment(.leading)
      }
      .padding(padding)
      .frame(maxWidth: .infinity, alignment: .leading)
      .background(MacDesignTokens.Colors.surface, in: shape)
      .overlay {
        if isHovered {
          shape.fill(Color.primary.opacity(0.028))
            .allowsHitTesting(false)
        }
      }
      .overlay {
        shape.stroke(
          isHovered
            ? MacDesignTokens.Colors.accent.opacity(0.38)
            : MacDesignTokens.Colors.separator.opacity(0.75),
          lineWidth: 0.7
        )
      }
      .contentShape(shape)
    }
    .buttonStyle(.plain)
    .onHover { isHovered = $0 }
    .animation(.easeOut(duration: MacDesignTokens.Control.interactionDuration), value: isHovered)
  }
}

/// Header trailing action: opens the paywall for free users, or the Settings
/// Plan tab for Pro users, labeled with their active plan duration.
private struct MacProHeaderButton: View {
  @Environment(PurchaseManager.self) private var purchaseManager
  @Environment(\.openWindow) private var openWindow
  @Environment(\.openSettings) private var openSettings
  @Environment(MacSettingsRouter.self) private var settingsRouter

  private var hasPro: Bool { purchaseManager.hasPro }

  private var planLabel: String? {
    guard let product = purchaseManager.activeProduct else { return nil }
    if product.type == .nonConsumable { return "Pro Lifetime" }
    switch product.subscriptionPeriod?.unit {
    case .month: return "Pro Monthly"
    case .year: return "Pro Yearly"
    default: return "Pro"
    }
  }

  @ViewBuilder
  var body: some View {
    if hasPro {
      planButton
        .buttonStyle(MacSecondaryButtonStyle())
    } else {
      planButton
        .buttonStyle(MacPrimaryButtonStyle())
    }
  }

  private var planButton: some View {
    Button {
      if hasPro {
        settingsRouter.request(.plan)
        openSettings()
      } else {
        openWindow(id: MacWindowID.proPaywall)
      }
    } label: {
      HStack(spacing: 5) {
        Image(systemName: hasPro ? "checkmark.seal.fill" : "crown.fill")
          .font(.system(size: 11, weight: .semibold))
        Text(hasPro ? (planLabel ?? "Pro") : "Unlock Pro")
          .font(.system(size: 12, weight: .semibold))
      }
      .lineLimit(1)
    }
    .help(hasPro ? "Manage your plan in Settings" : "Unlock BYOK Pro")
    .accessibilityLabel(hasPro ? "Manage plan" : "Unlock BYOK Pro")
    .accessibilityValue(hasPro ? (planLabel ?? "Pro") : "")
  }
}

struct MacTranscriptFindScrollTarget: Equatable {
  let token = UUID()
  let messageID: ChatMessageID
  let isSameMessage: Bool
  let messageAnchor: UnitPoint

  init(
    messageID: ChatMessageID,
    isSameMessage: Bool = false,
    messageAnchor: UnitPoint = .center
  ) {
    self.messageID = messageID
    self.isSameMessage = isSameMessage
    self.messageAnchor = messageAnchor
  }
}

private struct MacTranscriptFindBar: View {
  @Binding var query: String
  let committedQuery: String
  let focusToken: Int
  let matchIndex: Int?
  let totalMatches: Int
  let onNext: () -> Void
  let onPrevious: () -> Void
  let onClose: () -> Void

  @Environment(\.macAppTheme) private var theme
  @FocusState private var isFocused: Bool
  @State private var draftQuery = ""
  @State private var debounceTask: Task<Void, Never>?

  private var statusText: String {
    let trimmed = draftQuery.trimmingCharacters(in: .whitespacesAndNewlines)
    guard !trimmed.isEmpty else { return "" }
    guard trimmed == committedQuery else { return "" }
    guard totalMatches > 0, let matchIndex else { return "No matches" }
    return "\(matchIndex + 1) of \(totalMatches)"
  }

  var body: some View {
    HStack(spacing: 6) {
      Image(systemName: "magnifyingglass")
        .font(.system(size: 11.5, weight: .medium))
        .foregroundStyle(theme.textMuted)

      TextField("Find in conversation", text: $draftQuery)
        .textFieldStyle(.plain)
        .font(.system(size: 12.5))
        .foregroundStyle(theme.textPrimary)
        .frame(width: 170)
        .focused($isFocused)
        .onSubmit {
          if draftQuery != query {
            debounceTask?.cancel()
            debounceTask = nil
            query = draftQuery
          } else if NSEvent.modifierFlags.contains(.shift) {
            onPrevious()
          } else {
            onNext()
          }
        }
        .onExitCommand(perform: onClose)

      if !statusText.isEmpty {
        Text(statusText)
          .font(.system(size: 11, weight: .medium))
          .monospacedDigit()
          .foregroundStyle(totalMatches == 0 ? theme.destructive : theme.textMuted)
          .lineLimit(1)
      }

      Divider()
        .frame(height: 14)

      Button("Previous Match", systemImage: "chevron.up", action: onPrevious)
        .labelStyle(.iconOnly)
        .font(.system(size: 11, weight: .semibold))
        .foregroundStyle(theme.textMuted)
        .buttonStyle(MacIconButtonStyle())
        .disabled(totalMatches == 0)
        .help("Previous match (⇧⌘G)")

      Button("Next Match", systemImage: "chevron.down", action: onNext)
        .labelStyle(.iconOnly)
        .font(.system(size: 11, weight: .semibold))
        .foregroundStyle(theme.textMuted)
        .buttonStyle(MacIconButtonStyle())
        .disabled(totalMatches == 0)
        .help("Next match (⌘G)")

      Button("Close Find", systemImage: "xmark", action: onClose)
        .labelStyle(.iconOnly)
        .font(.system(size: 10.5, weight: .semibold))
        .foregroundStyle(theme.textMuted)
        .buttonStyle(MacIconButtonStyle())
        .help("Close find bar (Esc)")
    }
    .padding(.leading, 10)
    .padding(.trailing, 6)
    .padding(.vertical, 5)
    .background(theme.surface, in: RoundedRectangle(cornerRadius: MacDesignTokens.Radius.medium, style: .continuous))
    .overlay {
      RoundedRectangle(cornerRadius: MacDesignTokens.Radius.medium, style: .continuous)
        .stroke(theme.separator, lineWidth: 0.85)
    }
    .shadow(color: .black.opacity(0.12), radius: 10, y: 4)
    .onAppear {
      draftQuery = query
      isFocused = true
    }
    .onDisappear {
      debounceTask?.cancel()
      debounceTask = nil
    }
    .onChange(of: focusToken) { _, _ in
      isFocused = true
    }
    .onChange(of: query) { _, externalQuery in
      if externalQuery.isEmpty && !draftQuery.isEmpty {
        debounceTask?.cancel()
        debounceTask = nil
        draftQuery = ""
      }
    }
    .onChange(of: draftQuery) { _, newValue in
      debounceTask?.cancel()
      let trimmed = newValue.trimmingCharacters(in: .whitespacesAndNewlines)
      if trimmed.isEmpty {
        debounceTask = nil
        if !query.isEmpty {
          query = ""
        }
        return
      }
      debounceTask = Task { @MainActor in
        try? await Task.sleep(for: .milliseconds(120))
        guard !Task.isCancelled else { return }
        if query != newValue {
          query = newValue
        }
      }
    }
  }
}

/// Shared builder for subtle, dismissible conversation bottom banners rendered by
/// `MacNativeTranscriptView`.
@MainActor
enum MacConversationBannerBuilder {
  static func banners(
    for conversation: ChatConversation,
    providers: MacProviderModel,
    chats: MacChatSessionModel,
    isGenerating: Bool,
    latestMessage: ChatMessage?,
    dismissedIDs: Set<String>,
    onDismiss: @escaping @MainActor (String) -> Void,
    chooseTarget: @escaping () -> Void,
    manageProviders: @escaping () -> Void,
    openAnalytics: (() -> Void)?
  ) -> [MacConversationBanner] {
    guard !isGenerating else { return [] }

    var banners: [MacConversationBanner] = []

    func appendIfNotDismissed(
      id: String,
      title: String,
      description: String,
      actions: [MacConversationBanner.Action]
    ) {
      guard !dismissedIDs.contains(id) else { return }
      banners.append(
        MacConversationBanner(
          id: id,
          title: title,
          description: description,
          actions: actions,
          onDismiss: {
            onDismiss(id)
          }
        )
      )
    }

    if let issue = chats.configurationIssue(for: conversation) {
      let spec = configurationIssueBannerSpec(
        for: issue,
        conversation: conversation,
        providers: providers,
        chooseTarget: chooseTarget,
        manageProviders: manageProviders
      )
      appendIfNotDismissed(
        id: spec.id,
        title: spec.title,
        description: spec.description,
        actions: spec.actions
      )
    }

    if StarterPreviewTarget.isStarterConversation(conversation),
      providers.accounts.isEmpty
    {
      let isStarterQuotaExhausted =
        chats.starterPreview?.canSend == false
        || (latestMessage.map { StarterPreviewTarget.isStarterQuotaExhausted($0) } ?? false)
      let isStarterFailure =
        latestMessage.map { StarterPreviewTarget.isStarterFailure($0) } ?? false

      if isStarterQuotaExhausted {
        appendIfNotDismissed(
          id: "starter.exhausted",
          title: "Free preview ended",
          description: "Connect your own provider API key to continue this conversation.",
          actions: [
            MacConversationBanner.Action(title: "Connect provider") {
              MacAppAnalytics.track(.connectProviderOpened, dimension: .starterExhausted)
              manageProviders()
            }
          ]
        )
      } else if isStarterFailure {
        appendIfNotDismissed(
          id: "starter.failed",
          title: "Connect your own provider",
          description: "The free preview couldn't complete this request. Connect your own provider API key to send requests directly.",
          actions: [
            MacConversationBanner.Action(title: "Connect provider") {
              MacAppAnalytics.track(.connectProviderOpened, dimension: .starterExhausted)
              manageProviders()
            }
          ]
        )
      }
    }

    let omitted = conversation.lastContextOmittedMessageCount
    if omitted > 0, latestMessage?.status != .failed {
      var actions: [MacConversationBanner.Action] = []
      if let openAnalytics {
        actions.append(
          MacConversationBanner.Action(title: "View usage", handler: openAnalytics)
        )
      }
      appendIfNotDismissed(
        id: "context.omitted.\(omitted)",
        title: "Context trimmed",
        description:
          "\(omitted) earlier \(omitted == 1 ? "message was" : "messages were") omitted from the latest request to fit the context window.",
        actions: actions
      )
    }

    return banners
  }

  private static func configurationIssueBannerSpec(
    for issue: MacChatConfigurationIssue,
    conversation: ChatConversation,
    providers: MacProviderModel,
    chooseTarget: @escaping () -> Void,
    manageProviders: @escaping () -> Void
  ) -> (id: String, title: String, description: String, actions: [MacConversationBanner.Action]) {
    let hasEnabledAccount = providers.accounts.contains(where: \.isEnabled)

    switch issue {
    case .providerMissing:
      return (
        id: "config.provider_missing.\(conversation.providerID.rawValue)",
        title: "Provider unavailable",
        description: "This chat references a provider that is no longer configured. Choose another model to continue.",
        actions: [
          hasEnabledAccount
            ? MacConversationBanner.Action(title: "Switch model", handler: chooseTarget)
            : MacConversationBanner.Action(title: "Connect provider", handler: manageProviders)
        ]
      )

    case .accountMissing:
      return (
        id: "config.account_deleted.\(conversation.accountID.rawValue)",
        title: "Connection removed",
        description: "The provider account used by this chat was deleted. Choose another connection to continue.",
        actions: [
          hasEnabledAccount
            ? MacConversationBanner.Action(title: "Switch model", handler: chooseTarget)
            : MacConversationBanner.Action(title: "Connect provider", handler: manageProviders)
        ]
      )

    case .accountDisabled(let label):
      return (
        id: "config.account_disabled.\(conversation.accountID.rawValue)",
        title: "Connection disabled",
        description: "\"\(label)\" is turned off. Switch models or re-enable it in Providers.",
        actions: [
          MacConversationBanner.Action(title: "Switch model", handler: chooseTarget),
          MacConversationBanner.Action(title: "Providers", handler: manageProviders),
        ]
      )

    case .missingCredential(let label):
      return (
        id: "config.missing_credential.\(conversation.accountID.rawValue)",
        title: "API key required",
        description: "\"\(label)\" is missing its API key. Add a key or switch models to continue.",
        actions: [
          MacConversationBanner.Action(title: "Add API key", handler: manageProviders),
          MacConversationBanner.Action(title: "Switch model", handler: chooseTarget),
        ]
      )

    case .modelMissing(let modelID):
      return (
        id: "config.model_missing.\(modelID.rawValue)",
        title: "Model unavailable",
        description: "The model used in this chat was removed. Choose another model to continue.",
        actions: [
          MacConversationBanner.Action(title: "Switch model", handler: chooseTarget)
        ]
      )

    case .modelUnavailable(let modelName):
      return (
        id: "config.model_unavailable.\(conversation.modelID.rawValue)",
        title: "Model unavailable",
        description: "\"\(modelName)\" is no longer available. Choose another model to continue.",
        actions: [
          MacConversationBanner.Action(title: "Switch model", handler: chooseTarget)
        ]
      )
    }
  }
}

/// Empty-conversation hero displayed by `MacNativeTranscriptView` (main window & Quick Chat).
@MainActor
struct MacTranscriptEmptyStateView: View {
  @Bindable var providers: MacProviderModel
  @Bindable var chats: MacChatSessionModel
  let conversationID: ConversationID?
  let conversation: ChatConversation?
  let activeProject: ChatProject?
  var targetOverride: MacChatTarget? = nil
  var compactLayout: Bool = false
  let bottomSpace: CGFloat
  let chooseTarget: () -> Void
  let manageProviders: () -> Void
  let openProjects: () -> Void

  var body: some View {
    GeometryReader { geometry in
      ScrollView {
        VStack(spacing: 0) {
          Spacer(minLength: compactLayout ? 14 : 24)
          Group {
            if conversationID == nil {
              newConversationEmptyState
            } else {
              existingEmptyConversationState
            }
          }
          .frame(maxWidth: MacDesignTokens.Layout.transcriptMaximumWidth)
          .frame(maxWidth: .infinity)
          .padding(.horizontal, compactLayout ? 14 : MacDesignTokens.Spacing.large)
          Spacer(minLength: compactLayout ? 14 : 24)
        }
        .frame(maxWidth: .infinity, minHeight: max(geometry.size.height - bottomSpace, 0))
        .padding(.bottom, bottomSpace)
      }
      .scrollIndicators(.automatic)
      .scrollBounceBehavior(.basedOnSize)
    }
  }

  @ViewBuilder
  private var existingEmptyConversationState: some View {
    if let conversation, let issue = chats.configurationIssue(for: conversation) {
      VStack(spacing: 14) {
        Image(systemName: "wrench.and.screwdriver")
          .font(.system(size: 28, weight: .medium))
          .foregroundStyle(.orange)
          .accessibilityHidden(true)

        Text("Finish setting up this chat")
          .font(.title2.weight(.semibold))
          .accessibilityAddTraits(.isHeader)

        Text(issue.message)
          .font(.callout)
          .foregroundStyle(MacDesignTokens.Colors.textMuted)
          .multilineTextAlignment(.center)
          .frame(maxWidth: 460)

        HStack(spacing: 10) {
          Button("Switch Model", action: chooseTarget)
            .buttonStyle(MacActionButtonStyle(.primary))
          Button("Open Providers", action: manageProviders)
            .buttonStyle(MacActionButtonStyle(.secondary))
        }
      }
      .frame(maxWidth: .infinity)
    } else {
      readyHeroView(subline: activeTargetSubline)
    }
  }

  @ViewBuilder
  private var newConversationEmptyState: some View {
    let readiness = chats.newChatSetupReadiness(project: activeProject)
    switch readiness {
    case .ready:
      readyHeroView(subline: activeTargetSubline)
    default:
      guidedSetupHero(for: readiness)
    }
  }

  private var activeTargetIsStarter: Bool {
    let resolvedTarget = conversationID == nil
      ? (targetOverride ?? chats.target(for: nil))
      : chats.target(for: conversationID)
    return resolvedTarget.map { StarterPreviewTarget.isStarterAccount($0.accountID) } ?? false
  }

  private var activeTargetSubline: String? {
    let resolvedTarget = conversationID == nil
      ? (targetOverride ?? chats.target(for: nil))
      : chats.target(for: conversationID)
    guard let target = resolvedTarget else { return nil }
    if StarterPreviewTarget.isStarterAccount(target.accountID) {
      let badge = chats.starterPreview?.badgeText ?? "Free"
      return "Using \(StarterPreviewTarget.providerDisplayName) · \(StarterPreviewTarget.modelDisplayName) · \(badge)"
    }
    let accountName = providers.account(target.accountID)?.label
      ?? conversation?.providerID.rawValue
      ?? "Provider"
    let modelName = providers.modelRecord(for: target.accountID, modelID: target.modelID)?.model.displayName
      ?? target.modelID.rawValue
    return "Using \(accountName) · \(modelName)"
  }

  @ViewBuilder
  private func readyHeroView(subline: String?) -> some View {
    if activeTargetIsStarter, providers.accounts.isEmpty {
      if chats.starterPreview?.canSend == true {
        MacStarterPreviewEmptyHero(
          availability: chats.starterPreview?.availability ?? .unknown,
          compactLayout: compactLayout,
          onAddProvider: manageProviders
        )
      } else {
        guidedSetupHero(for: .noConnection)
      }
    } else if compactLayout {
      VStack(spacing: 10) {
        Image(systemName: chats.isTemporary ? "eye.slash" : "bubble.left.and.bubble.right")
          .font(.system(size: 24, weight: .medium))
          .foregroundStyle(MacDesignTokens.Colors.accent)
          .accessibilityHidden(true)

        Text(chats.isTemporary ? "Temporary Chat" : "Quick Chat")
          .font(.title3.weight(.semibold))
          .foregroundStyle(MacDesignTokens.Colors.textPrimary)
          .accessibilityAddTraits(.isHeader)

        if chats.isTemporary {
          Text("Not saved to history, search, or backups. Prompts are still sent to your selected provider.")
            .font(.caption)
            .foregroundStyle(MacDesignTokens.Colors.textMuted)
            .multilineTextAlignment(.center)
            .frame(maxWidth: 276)
        }

        if let subline {
          Text(subline)
            .font(chats.isTemporary ? .caption2 : .caption)
            .foregroundStyle(MacDesignTokens.Colors.textMuted)
            .multilineTextAlignment(.center)
        }
      }
      .frame(maxWidth: .infinity)
    } else {
      fullReadyHeroView(subline: subline)
    }
  }

  private func fullReadyHeroView(subline: String?) -> some View {
    VStack(spacing: 14) {
      Image(systemName: "bubble.left.and.bubble.right")
        .font(.system(size: 28, weight: .medium))
        .foregroundStyle(MacDesignTokens.Colors.accent)
        .accessibilityHidden(true)

      Text("How can I help?")
        .font(.title2.weight(.semibold))
        .multilineTextAlignment(.center)
        .accessibilityAddTraits(.isHeader)

      if let subline {
        Text(subline)
          .font(.callout)
          .foregroundStyle(MacDesignTokens.Colors.textMuted)
          .multilineTextAlignment(.center)
      }
    }
    .frame(maxWidth: .infinity)
  }

  private func guidedSetupHero(for readiness: MacChatSetupReadiness) -> some View {
    let icon: String
    let title: String
    let description: String
    let primaryLabel: String
    let primaryIcon: String
    let primaryAction: () -> Void

    switch readiness {
    case .noConnection:
      icon = "key.horizontal"
      title = "Welcome to BYOK Chat"
      description = activeProject.map {
        "Add an AI provider before starting a chat in \($0.name)."
      } ?? "Connect a cloud API key or a local server like Ollama or LM Studio to start chatting."
      primaryLabel = "Add AI Provider"
      primaryIcon = "plus"
      primaryAction = manageProviders

    case .missingCredential(let accountLabel):
      icon = "key.slash"
      title = "Finish setting up \(accountLabel)"
      description = "\(accountLabel) needs an API key before it can be used."
      primaryLabel = "Open Providers"
      primaryIcon = "key.fill"
      primaryAction = manageProviders

    case .noModel(let accountLabel):
      icon = "rectangle.stack.badge.plus"
      title = "Choose a model"
      description = "Refresh or add a model for \(accountLabel) before starting a chat."
      primaryLabel = "Open Providers"
      primaryIcon = "rectangle.stack.fill"
      primaryAction = manageProviders

    case .projectAccountUnavailable(let projectName):
      icon = "folder.badge.questionmark"
      title = "Project connection unavailable"
      description = "The provider account selected for \(projectName) is unavailable or disabled. Choose another account in project defaults."
      primaryLabel = "Open Projects"
      primaryIcon = "folder.badge.gearshape"
      primaryAction = openProjects

    case .projectModelUnavailable(let projectName):
      icon = "folder.badge.questionmark"
      title = "Project model unavailable"
      description = "The default model selected for \(projectName) is no longer available. Choose another model in project defaults."
      primaryLabel = "Open Projects"
      primaryIcon = "folder.badge.gearshape"
      primaryAction = openProjects

    case .ready:
      icon = "sparkles"
      title = "How can I help?"
      description = ""
      primaryLabel = "Open Providers"
      primaryIcon = "sparkles"
      primaryAction = manageProviders
    }

    return ContentUnavailableView {
      Label(title, systemImage: icon)
    } description: {
      Text(description)
    } actions: {
      Button(primaryLabel, systemImage: primaryIcon, action: primaryAction)
        .buttonStyle(MacActionButtonStyle(.primary))
    }
    .frame(maxWidth: .infinity)
  }
}

private struct MacTranscriptSkeletonView: View {
  let bottomSpace: CGFloat

  var body: some View {
    Color.clear
      .frame(minWidth: 0, maxWidth: .infinity, minHeight: 0, maxHeight: .infinity)
      .background(MacDesignTokens.Colors.canvas)
      .overlay(alignment: .bottom) {
        MacTranscriptSkeletonContent()
          .frame(maxWidth: MacDesignTokens.Layout.transcriptMaximumWidth, alignment: .leading)
          .frame(maxWidth: .infinity, alignment: .center)
          .padding(.horizontal, MacDesignTokens.Spacing.large)
          .padding(.top, MacDesignTokens.Spacing.transcriptTop)
          .padding(.bottom, bottomSpace + 28)
      }
      .clipped()
      .accessibilityElement(children: .ignore)
      .accessibilityLabel("Loading conversation")
  }
}

struct MacTranscriptSkeletonContent: View {
  @Environment(\.accessibilityReduceMotion) private var reduceMotion
  @State private var isPulsing = false

  var body: some View {
    VStack(alignment: .leading, spacing: 36) {
      userBubbleSkeleton(widths: [240])

      assistantSkeleton(
        lineWidths: [540, 490, 340],
        includesCard: false
      )

      userBubbleSkeleton(widths: [310, 180])

      assistantSkeleton(
        lineWidths: [580, 520, 410],
        includesCard: true
      )
    }
    .opacity(reduceMotion ? 0.72 : (isPulsing ? 0.88 : 0.48))
    .onAppear {
      guard !reduceMotion else { return }
      withAnimation(.easeInOut(duration: 1.05).repeatForever(autoreverses: true)) {
        isPulsing = true
      }
    }
  }

  private func userBubbleSkeleton(widths: [CGFloat]) -> some View {
    HStack {
      Spacer(minLength: 80)
      VStack(alignment: .leading, spacing: 8) {
        ForEach(Array(widths.enumerated()), id: \.offset) { _, width in
          skeletonBar(maxWidth: width, height: 11, opacity: 0.085)
        }
      }
      .padding(.horizontal, 14)
      .padding(.vertical, 12)
      .background(
        Color.primary.opacity(0.045),
        in: RoundedRectangle(cornerRadius: MacDesignTokens.Radius.message, style: .continuous)
      )
    }
  }

  private func assistantSkeleton(lineWidths: [CGFloat], includesCard: Bool) -> some View {
    VStack(alignment: .leading, spacing: 11) {
      ForEach(Array(lineWidths.enumerated()), id: \.offset) { _, width in
        skeletonBar(maxWidth: width, height: 11, opacity: 0.07)
      }

      if includesCard {
        RoundedRectangle(cornerRadius: 10, style: .continuous)
          .fill(Color.primary.opacity(0.04))
          .overlay {
            RoundedRectangle(cornerRadius: 10, style: .continuous)
              .stroke(Color.primary.opacity(0.06), lineWidth: 0.75)
          }
          .frame(maxWidth: 520, minHeight: 74, maxHeight: 74)
          .padding(.top, 4)
      }

      HStack(spacing: 8) {
        Circle()
          .fill(Color.primary.opacity(0.06))
          .frame(width: 14, height: 14)
        Circle()
          .fill(Color.primary.opacity(0.06))
          .frame(width: 14, height: 14)
      }
      .padding(.top, 4)
    }
    .frame(maxWidth: .infinity, alignment: .leading)
  }

  private func skeletonBar(maxWidth: CGFloat, height: CGFloat, opacity: CGFloat) -> some View {
    Capsule(style: .continuous)
      .fill(Color.primary.opacity(opacity))
      .frame(maxWidth: maxWidth, minHeight: height, maxHeight: height)
  }
}

nonisolated enum MacComposerSupport: Sendable {
  enum ReturnKeyAction: Equatable, Sendable {
    case send
    case insertNewline
    case passThroughToEditor
    case swallow
  }

  static func returnKeyAction(
    modifiers: EventModifiers,
    hasMarkedText: Bool,
    canSend: Bool
  ) -> ReturnKeyAction {
    if hasMarkedText {
      return .passThroughToEditor
    }
    if modifiers.contains(.shift) || modifiers.contains(.option) {
      return .insertNewline
    }
    if modifiers.contains(.control) {
      return .passThroughToEditor
    }
    if modifiers.contains(.command) || modifiers.isEmpty {
      return canSend ? .send : .swallow
    }
    return .passThroughToEditor
  }

  /// Checks whether any pending composer attachment is incompatible with the
  /// currently selected provider/model. Uses `isTextLike` for metadata-only
  /// pending files (whose bytes live on disk) and allows unsupported image
  /// MIME types that will be auto-transcoded to JPEG on send.
  static func attachmentCompatibilityWarning(
    attachments: [ChatAttachment],
    providerKind: ProviderKind,
    capabilities: ResolvedModelCapabilities
  ) -> String? {
    guard !attachments.isEmpty else { return nil }

    for attachment in attachments {
      if attachment.byteCount > MacAttachmentImporter.maximumFileBytes {
        return "\(attachment.filename) exceeds the 20 MB attachment limit."
      }

      let mime = attachment.mimeType.lowercased()
      let capability: ModelCapability = if attachment.isImage {
        .imageInput
      } else if mime.hasPrefix("audio/") {
        .audioInput
      } else if attachment.isTextLike {
        .textInput
      } else {
        .fileInput
      }

      if capabilities[capability] == .unsupported {
        return "\(attachment.filename) is not supported by the selected model. Choose another model or remove it."
      }

      if providerKind == .anthropic {
        if attachment.isImage, attachment.byteCount > 5 * 1_024 * 1_024 {
          return "\(attachment.filename) exceeds Anthropic's 5 MB image limit."
        }
        if !attachment.isImage, !attachment.isTextLike, mime != "application/pdf" {
          return "Anthropic supports text files, images, and PDFs. Remove \(attachment.filename) or switch models."
        }
      }
    }

    return nil
  }

  static func attachmentBudgetSummary(count: Int, totalBytes: Int) -> String {
    let size = ByteCountFormatter.string(fromByteCount: Int64(max(0, totalBytes)), countStyle: .file)
    return "\(count) / \(MacAttachmentImporter.maximumCount) · \(size)"
  }

  static func mergedPromptText(current: String, presetPrompt: String) -> String? {
    GlobalPromptPresetPolicy.mergedDraftText(current: current, presetPrompt: presetPrompt)
  }
}

struct MacComposerView: View {
  @Bindable var providers: MacProviderModel
  @Bindable var chats: MacChatSessionModel
  @Bindable var mcp: MacMCPModel
  let conversationID: ConversationID?
  let hasConfigurationIssue: Bool
  let focusRequestID: Int
  let attachments: [ChatAttachment]
  let isSending: Bool
  let isImportingAttachments: Bool
  @Binding var showingTargetPopover: Bool
  var compactLayout = false
  var showsToolsAndProjects = true
  var draftOverride: Binding<String>? = nil
  var targetOverride: MacChatTarget? = nil
  var onApplyTargetOverride: (@MainActor (MacChatTarget) async -> Bool)? = nil
  var openGlobalPrompts: (() -> Void)? = nil
  var voiceInterruptRequestID = 0
  var registerVoiceCancelHandler: (@MainActor ((@MainActor () -> Bool)?) -> Void)? = nil
  let manageProviders: () -> Void
  let configureTools: () -> Void
  let runAttachmentImport: (@escaping @MainActor () async -> [ChatAttachment]?) -> Void
  let removeAttachment: (String) -> Void
  let send: (String, [ChatAttachment]) -> Void

  private enum AttachmentPopoverPage {
    case main
    case projectFiles
    case prompts
  }

  @Environment(MacWorkspaceModel.self) private var workspace
  @Environment(MacPreferencesModel.self) private var preferences
  @Environment(MacSettingsRouter.self) private var settingsRouter
  @Environment(\.openSettings) private var openSettings
  @FocusState private var editorFocused: Bool
  @State private var urlDropTargeted = false
  @State private var imageDropTargeted = false
  @State private var showingAttachmentPopover = false
  @State private var attachmentPopoverPage: AttachmentPopoverPage = .main
  @State private var showingFileImporter = false
  @State private var showingLibraryPicker = false
  @State private var previewingAttachment: ChatAttachment?
  @State private var showingStarterInfoPopover = false
  @State private var suppressComposerRefocusOnPopoverDismiss = false
  @State private var voiceController = VoiceInputController()
  @State private var isRecordingPulseExpanded = false

  private var fileDropTargeted: Bool {
    urlDropTargeted || imageDropTargeted
  }

  private var target: MacChatTarget? {
    if conversationID == nil, let targetOverride {
      return targetOverride
    }
    return chats.target(for: conversationID)
  }

  private var selectedAccount: ProviderAccount? {
    providers.account(target?.accountID)
  }

  private var selectedModel: ProviderModel? {
    guard let target else { return nil }
    return providers.modelRecord(for: target.accountID, modelID: target.modelID)?.model
  }

  private var isStreaming: Bool {
    chats.isGenerating(conversationID)
  }

  private var isStarterTarget: Bool {
    target.map { StarterPreviewTarget.isStarterAccount($0.accountID) } ?? false
  }

  private var isAttachmentEditingDisabled: Bool {
    isStreaming || isSending || target == nil
  }

  private var isAtAttachmentLimit: Bool {
    attachments.count >= MacAttachmentImporter.maximumCount
  }

  private var remainingAttachmentSlots: Int {
    max(0, MacAttachmentImporter.maximumCount - attachments.count)
  }

  private var totalAttachmentBytes: Int {
    attachments.reduce(0) { $0 + $1.byteCount }
  }

  private var attachmentCompatibilityWarning: String? {
    guard let target, !attachments.isEmpty else { return nil }
    let capabilities = providers.capabilities(accountID: target.accountID, modelID: target.modelID)
    let providerKind = selectedAccount?.kind ?? .openAICompatible
    return MacComposerSupport.attachmentCompatibilityWarning(
      attachments: attachments,
      providerKind: providerKind,
      capabilities: capabilities
    )
  }

  private var draftBinding: Binding<String> {
    if let draftOverride {
      return draftOverride
    }
    return Binding(
      get: { chats.draft(for: conversationID) },
      set: { chats.setDraft($0, conversationID: conversationID) }
    )
  }

  private var canSend: Bool {
    (!draftBinding.wrappedValue.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
      || !attachments.isEmpty)
      && target != nil
      && !hasConfigurationIssue
      && attachmentCompatibilityWarning == nil
      && !isStreaming
      && !isSending
      && !isImportingAttachments
      && !voiceController.isActive
  }

  private var canStartVoiceInput: Bool {
    target != nil
      && !isSending
      && !isImportingAttachments
      && !voiceController.isActive
  }

  private var projectFiles: [ProjectFile] {
    guard showsToolsAndProjects else { return [] }
    if let conversationID {
      return workspace.projectFiles(conversationID: conversationID)
    }
    return workspace.projectFiles(projectID: chats.newChatProjectID)
  }

  private var projectPromptPresets: [ProjectPromptPreset] {
    guard showsToolsAndProjects else { return [] }
    if let conversationID {
      return workspace.promptPresets(conversationID: conversationID)
    }
    return workspace.promptPresets(projectID: chats.newChatProjectID)
  }

  private var globalPromptPresets: [ProjectPromptPreset] {
    preferences.globalPromptPresets
  }

  private var hasPromptPresets: Bool {
    !projectPromptPresets.isEmpty || !globalPromptPresets.isEmpty
  }

  private var enabledToolCount: Int {
    guard showsToolsAndProjects else { return 0 }
    let configuration: MCPChatToolConfiguration
    if let conversationID {
      configuration = mcp.chatConfiguration(for: conversationID)
    } else {
      configuration = mcp.effectiveDraftConfiguration(
        draft: chats.newChatMCPConfiguration,
        projectID: chats.newChatProjectID
      )
    }
    return mcp.activeToolCount(for: configuration)
  }

  private var borderColor: Color {
    if fileDropTargeted {
      return MacDesignTokens.Colors.accent
    }
    if voiceController.isRecording {
      return MacDesignTokens.Colors.accent.opacity(0.75)
    }
    if editorFocused {
      return MacDesignTokens.Colors.accent.opacity(0.55)
    }
    return MacDesignTokens.Colors.separator.opacity(0.8)
  }

  private var isShowingVoiceErrorAlert: Binding<Bool> {
    Binding(
      get: { voiceController.phase.failure != nil },
      set: { isPresented in
        if !isPresented {
          voiceController.dismissError()
        }
      }
    )
  }

  var body: some View {
    VStack(alignment: .leading, spacing: 0) {
      if let warning = attachmentCompatibilityWarning {
        attachmentWarningBar(warning)
      }

      if !attachments.isEmpty {
        VStack(alignment: .leading, spacing: 4) {
          HStack(spacing: 6) {
            Text("Attachments")
              .font(.system(size: 11, weight: .semibold))
              .foregroundStyle(MacDesignTokens.Colors.textMuted)
            Spacer(minLength: 8)
            Text(
              MacComposerSupport.attachmentBudgetSummary(
                count: attachments.count,
                totalBytes: totalAttachmentBytes
              )
            )
            .font(.system(size: 11, weight: .medium).monospacedDigit())
            .foregroundStyle(
              isAtAttachmentLimit ? Color.orange : MacDesignTokens.Colors.textMuted
            )
          }
          .padding(.horizontal, 14)

          MacAttachmentStrip(
            attachments: attachments,
            presentation: .composer,
            remove: removeAttachment,
            addAttachment: { showingFileImporter = true },
            isImportingAttachments: isImportingAttachments,
            isEditingDisabled: isAttachmentEditingDisabled,
            onOpenAttachment: { previewingAttachment = $0 }
          )
          .padding(.horizontal, 12)
        }
        .padding(.top, 9)
        .padding(.bottom, 3)
      }

      messageField
        .padding(.horizontal, 14)
        .padding(.top, attachments.isEmpty ? 8 : 2)
        .padding(.bottom, 3)

      Group {
        if voiceController.isActive {
          voiceRecordingControls
        } else {
          bottomControls
        }
      }
      .padding(.horizontal, 10)
      .padding(.bottom, 8)
    }
    .background(
      fileDropTargeted ? MacDesignTokens.Colors.accentSoft : MacDesignTokens.Colors.surface,
      in: composerShape
    )
    .clipShape(composerShape)
    .overlay {
      composerShape
        .stroke(
          borderColor,
          lineWidth: fileDropTargeted ? 1.5 : ((editorFocused || voiceController.isRecording) ? 1 : 0.75)
        )
    }
    .overlay {
      if fileDropTargeted {
        composerDropOverlay
      }
    }
    .shadow(color: .black.opacity(0.10), radius: 14, y: 5)
    .animation(.easeOut(duration: MacDesignTokens.Control.interactionDuration), value: editorFocused)
    .animation(.easeOut(duration: MacDesignTokens.Control.interactionDuration), value: fileDropTargeted)
    .animation(.easeOut(duration: MacDesignTokens.Control.interactionDuration), value: voiceController.phase)
    .fileImporter(
      isPresented: $showingFileImporter,
      allowedContentTypes: [.item],
      allowsMultipleSelection: true
    ) { result in
      switch result {
      case .success(let urls):
        importURLs(urls)
      case .failure(let error):
        MacAppAnalytics.reportError(
          operation: "attach_file_picker",
          component: "attachments",
          error: error
        )
        chats.errorMessage = error.localizedDescription
      }
    }
    .sheet(isPresented: $showingLibraryPicker) {
      MacLibraryAttachmentPickerView(
        workspace: workspace,
        excludedIDs: Set(attachments.map(\.id)),
        existingAttachmentByteCount: totalAttachmentBytes,
        attach: { additions in
          runAttachmentImport { additions }
        }
      )
    }
    .sheet(item: $previewingAttachment) { attachment in
      MacAttachmentPreviewSheet(
        attachment: attachment,
        loadData: { id in
          await chats.attachmentData(id)
        },
        preferLoadData: true
      )
    }
    .dropDestination(for: URL.self) { urls, _ in
      guard !urls.isEmpty, !isAttachmentEditingDisabled else { return false }
      importURLs(urls)
      return true
    } isTargeted: { targeted in
      urlDropTargeted = targeted && !isAttachmentEditingDisabled
    }
    .dropDestination(for: MacDroppedImage.self) { images, _ in
      guard !images.isEmpty, !isAttachmentEditingDisabled else { return false }
      importImages(images)
      return true
    } isTargeted: { targeted in
      imageDropTargeted = targeted && !isAttachmentEditingDisabled
    }
    .onChange(of: focusRequestID) { _, _ in
      if !voiceController.isActive {
        editorFocused = true
      }
    }
    .onChange(of: conversationID) { _, _ in
      urlDropTargeted = false
      imageDropTargeted = false
      voiceController.handleInterruption()
      if showingTargetPopover {
        suppressComposerRefocusOnPopoverDismiss = true
        showingTargetPopover = false
      }
    }
    .onChange(of: voiceInterruptRequestID) { _, _ in
      voiceController.handleInterruption()
    }
    .onAppear {
      registerVoiceCancelHandler? {
        guard voiceController.isActive else { return false }
        voiceController.cancel()
        return true
      }
    }
    .onDisappear {
      registerVoiceCancelHandler?(nil)
      voiceController.handleInterruption()
    }
    .alert(
      voiceController.phase.failure?.alertTitle ?? "Voice Input Unavailable",
      isPresented: isShowingVoiceErrorAlert,
      presenting: voiceController.phase.failure
    ) { error in
      if error.isPermissionError {
        Button("Open System Settings") {
          voiceController.dismissError()
          VoiceInputController.openPrivacySettings(for: error)
        }
        Button("Cancel", role: .cancel) {
          voiceController.dismissError()
        }
      } else {
        Button("Try Again") {
          voiceController.dismissError()
          startVoiceInput()
        }
        Button("OK", role: .cancel) {
          voiceController.dismissError()
        }
      }
    } message: { error in
      Text(error.localizedDescription)
    }
  }

  private var composerShape: RoundedRectangle {
    RoundedRectangle(cornerRadius: compactLayout ? 14 : 18, style: .continuous)
  }

  private var composerDropOverlay: some View {
    ZStack {
      composerShape
        .fill(MacDesignTokens.Colors.accentSoft.opacity(0.85))
      composerShape
        .strokeBorder(
          MacDesignTokens.Colors.accent,
          style: StrokeStyle(lineWidth: 1.5, dash: [6, 4])
        )
      Label(
        isAtAttachmentLimit
          ? "Attachment limit reached (\(MacAttachmentImporter.maximumCount)/\(MacAttachmentImporter.maximumCount))"
          : "Drop files or images to attach",
        systemImage: isAtAttachmentLimit ? "exclamationmark.circle" : "arrow.down.doc"
      )
      .font(.system(size: 13, weight: .semibold))
      .foregroundStyle(isAtAttachmentLimit ? Color.orange : MacDesignTokens.Colors.accent)
      .padding(.horizontal, 14)
      .padding(.vertical, 8)
      .background(MacDesignTokens.Colors.surface.opacity(0.92), in: Capsule())
    }
    .allowsHitTesting(false)
  }

  private func attachmentWarningBar(_ message: String) -> some View {
    HStack(spacing: 8) {
      Image(systemName: "exclamationmark.triangle.fill")
        .font(.system(size: 11.5, weight: .semibold))
        .foregroundStyle(.orange)
        .accessibilityHidden(true)

      Text(message)
        .font(.caption)
        .foregroundStyle(MacDesignTokens.Colors.textPrimary)
        .fixedSize(horizontal: false, vertical: true)

      Spacer(minLength: 6)

      Button("Switch Model") {
        editorFocused = false
        showingTargetPopover = true
      }
      .buttonStyle(MacActionButtonStyle(.secondary, size: .small))
      .disabled(isStreaming || isSending)
    }
    .padding(.horizontal, 12)
    .padding(.vertical, 8)
    .background(Color.orange.opacity(0.10))
    .overlay(alignment: .bottom) {
      Rectangle()
        .fill(Color.orange.opacity(0.28))
        .frame(height: 0.75)
    }
  }

  private var messageField: some View {
    TextField(
      target == nil
        ? "Set up a provider to chat…"
        : (voiceController.isRecording
          ? "Listening…"
          : (isStreaming ? "Draft a follow-up message…" : "Message…")),
      text: draftBinding,
      axis: .vertical
    )
    .textFieldStyle(.plain)
    .font(.system(size: compactLayout ? 14 : 15))
    .lineLimit(compactLayout ? 1...6 : 1...8)
    .focused($editorFocused)
    .padding(.horizontal, 3)
    .padding(.vertical, 6)
    .disabled(target == nil || voiceController.isActive)
    .accessibilityLabel("Message")
    .accessibilityHint(
      target == nil
        ? "Set up a provider before composing a message"
        : "Return sends. Shift Return or Option Return inserts a new line"
    )
    .onKeyPress(keys: [.return], phases: .down) { press in
      let textView = NSApp.keyWindow?.firstResponder as? NSTextView
      let hasMarkedText = textView?.hasMarkedText() == true
      switch MacComposerSupport.returnKeyAction(
        modifiers: press.modifiers,
        hasMarkedText: hasMarkedText,
        canSend: canSend
      ) {
      case .send:
        submit()
        return .handled
      case .insertNewline:
        if let textView {
          textView.insertNewlineIgnoringFieldEditor(nil)
        } else {
          draftBinding.wrappedValue.append("\n")
        }
        return .handled
      case .passThroughToEditor:
        return .ignored
      case .swallow:
        return .handled
      }
    }
    .onKeyPress(characters: CharacterSet(charactersIn: "vV"), phases: .down) { press in
      guard press.modifiers == .command,
        !isAttachmentEditingDisabled,
        !isImportingAttachments,
        MacAttachmentImporter.pasteboardPrefersAttachmentOnPaste()
      else {
        return .ignored
      }
      importPasteboard()
      return .handled
    }
  }

  private var bottomControls: some View {
    HStack(spacing: 8) {
      attachmentMenu
      targetButton

      Spacer(minLength: 10)
      voiceButton
      sendButton
    }
    .frame(minHeight: 34)
  }

  private var voiceButton: some View {
    MacComposerVoiceButton(
      isDisabled: !canStartVoiceInput,
      action: startVoiceInput
    )
    .keyboardShortcut("m", modifiers: [.command, .shift])
  }

  private var voiceRecordingControls: some View {
    HStack(spacing: 10) {
      Button {
        voiceController.cancel()
      } label: {
        Image(systemName: "xmark")
          .font(.system(size: 12.5, weight: .semibold))
          .foregroundStyle(MacDesignTokens.Colors.textMuted)
          .frame(width: 30, height: 30)
          .background(Color.primary.opacity(0.06), in: Circle())
          .contentShape(Circle())
      }
      .buttonStyle(.plain)
      .keyboardShortcut(.cancelAction)
      .help("Cancel voice input (Esc)")
      .accessibilityLabel("Cancel voice input")

      Spacer(minLength: 6)

      macVoiceStatusView

      Spacer(minLength: 6)

      if voiceController.isRecording {
        Text(compactLayout ? "Esc · ↵" : "Esc cancel · ↵ done")
          .font(.system(size: 11, weight: .medium))
          .foregroundStyle(MacDesignTokens.Colors.textMuted)
          .lineLimit(1)
      }

      Button {
        voiceController.stopAndCommit()
      } label: {
        Group {
          if voiceController.phase == .finalizing {
            ProgressView()
              .controlSize(.small)
              .tint(.white)
          } else {
            Image(systemName: "checkmark")
              .font(.system(size: 13, weight: .bold))
              .foregroundStyle(.white)
          }
        }
        .frame(width: 34, height: 34)
        .background(MacDesignTokens.Colors.accent, in: Circle())
        .contentShape(Circle())
      }
      .buttonStyle(.plain)
      .disabled(voiceController.phase == .finalizing)
      .keyboardShortcut(.defaultAction)
      .help("Finish voice input (Return)")
      .accessibilityLabel(voiceController.phase == .finalizing ? "Finalizing voice input" : "Done speaking")
    }
    .frame(minHeight: 34)
  }

  @ViewBuilder
  private var macVoiceStatusView: some View {
    switch voiceController.phase {
    case .requestingPermission:
      HStack(spacing: 8) {
        ProgressView()
          .controlSize(.small)
        Text("Starting microphone…")
          .font(.system(size: 12, weight: .medium))
          .foregroundStyle(MacDesignTokens.Colors.textMuted)
      }
    case .preparingModel:
      HStack(spacing: 8) {
        ProgressView()
          .controlSize(.small)
        Text("Preparing on-device speech…")
          .font(.system(size: 12, weight: .medium))
          .foregroundStyle(MacDesignTokens.Colors.textMuted)
      }
    case .finalizing:
      HStack(spacing: 8) {
        ProgressView()
          .controlSize(.small)
        Text("Finalizing…")
          .font(.system(size: 12, weight: .medium))
          .foregroundStyle(MacDesignTokens.Colors.textMuted)
      }
    case .recording:
      HStack(spacing: 10) {
        HStack(spacing: 6) {
          Circle()
            .fill(Color.red)
            .frame(width: 7.5, height: 7.5)
            .scaleEffect(isRecordingPulseExpanded ? 1.18 : 0.85)
            .opacity(isRecordingPulseExpanded ? 1 : 0.55)
            .onAppear {
              withAnimation(.easeInOut(duration: 0.75).repeatForever(autoreverses: true)) {
                isRecordingPulseExpanded = true
              }
            }
            .onDisappear {
              isRecordingPulseExpanded = false
            }
          Text(voiceController.formattedElapsed)
            .font(.system(size: 12, weight: .semibold).monospacedDigit())
            .foregroundStyle(MacDesignTokens.Colors.textPrimary)
        }
        VoiceWaveformView(
          levels: voiceController.audioLevels,
          tint: MacDesignTokens.Colors.accent,
          barWidth: 2.2,
          barSpacing: 2.2,
          minBarHeight: 3,
          maxBarHeight: 15
        )
      }
      .accessibilityElement(children: .combine)
      .accessibilityLabel("Recording voice input, \(voiceController.formattedElapsed)")
    case .idle, .failed:
      EmptyView()
    }
  }

  private func startVoiceInput() {
    guard canStartVoiceInput else { return }
    editorFocused = false
    showingAttachmentPopover = false
    showingTargetPopover = false
    voiceController.dismissError()
    let binding = draftBinding
    voiceController.start(
      currentDraft: binding.wrappedValue,
      onDraftChange: { updated in
        binding.wrappedValue = updated
      },
      onCommitComplete: { didAppendText in
        if didAppendText {
          editorFocused = true
        }
      }
    )
  }

  private var attachmentMenu: some View {
    Button {
      editorFocused = false
      showingAttachmentPopover.toggle()
    } label: {
      MacComposerPlusButtonLabel(
        isImporting: isImportingAttachments,
        isDisabled: isAttachmentEditingDisabled || isImportingAttachments
      )
    }
    .buttonStyle(.plain)
    .popover(isPresented: $showingAttachmentPopover, arrowEdge: .top) {
      attachmentPopoverContent
        .presentationBackground(MacDesignTokens.Colors.surface)
    }
    .onChange(of: showingAttachmentPopover) { _, isPresented in
      if !isPresented {
        attachmentPopoverPage = .main
      }
    }
    .disabled(isAttachmentEditingDisabled || isImportingAttachments)
    .accessibilityLabel(isImportingAttachments ? "Importing attachments" : "Add or configure")
    .help(
      isImportingAttachments
        ? "Importing attachments…"
        : "Add attachments, project prompts, or configure chat tools"
    )
  }

  private var attachmentPopoverContent: some View {
    MacThemedActionPopoverContainer(minWidth: 224, maxWidth: 268) {
      switch attachmentPopoverPage {
      case .main:
        mainAttachmentPopoverContent
      case .projectFiles:
        projectFilesPopoverContent
      case .prompts:
        promptsPopoverContent
      }
    }
  }

  @ViewBuilder
  private var mainAttachmentPopoverContent: some View {
    if isAtAttachmentLimit {
      HStack(spacing: 8) {
        Image(systemName: "exclamationmark.circle")
          .font(.system(size: 12, weight: .medium))
          .foregroundStyle(.orange)
          .frame(width: 16, alignment: .center)
        Text("Attachment limit reached (\(MacAttachmentImporter.maximumCount)/\(MacAttachmentImporter.maximumCount))")
          .font(.system(size: 11.5, weight: .medium))
          .foregroundStyle(MacDesignTokens.Colors.textMuted)
          .lineLimit(1)
      }
      .padding(.horizontal, 8)
      .frame(height: 26, alignment: .leading)

      MacThemedPopoverDivider()
    }

    MacThemedPopoverActionRow(title: "Choose Files", systemImage: "doc.badge.plus") {
      runAttachmentPopoverAction { showingFileImporter = true }
    }
    .disabled(isAtAttachmentLimit)

    MacThemedPopoverActionRow(title: "Paste Image or File", systemImage: "doc.on.clipboard") {
      runAttachmentPopoverAction(importPasteboard)
    }
    .disabled(isAtAttachmentLimit)

    MacThemedPopoverDivider()

    MacThemedPopoverActionRow(title: "From Library", systemImage: "books.vertical") {
      runAttachmentPopoverAction { showingLibraryPicker = true }
    }
    .disabled(isAtAttachmentLimit)

    if !projectFiles.isEmpty {
      MacThemedPopoverActionRow(
        title: "Project Files",
        systemImage: "folder.badge.plus",
        showsDisclosureChevron: true
      ) {
        attachmentPopoverPage = .projectFiles
      }
    }

    if hasPromptPresets {
      MacThemedPopoverDivider()

      MacThemedPopoverActionRow(
        title: "Prompts",
        systemImage: "text.bubble",
        showsDisclosureChevron: true
      ) {
        attachmentPopoverPage = .prompts
      }
    }

    if showsToolsAndProjects {
      MacThemedPopoverDivider()

      MacThemedPopoverActionRow(
        title: enabledToolCount == 0 ? "Tools" : "Tools · \(enabledToolCount)",
        systemImage: "wrench.and.screwdriver"
      ) {
        runAttachmentPopoverAction(configureTools)
      }
    }
  }

  @ViewBuilder
  private var projectFilesPopoverContent: some View {
    let attachedIDs = Set(attachments.map(\.id))
    let rows = VStack(alignment: .leading, spacing: 2) {
      ForEach(projectFiles) { file in
        let isAttached = attachedIDs.contains(file.id)
        MacThemedPopoverActionRow(
          title: file.filename,
          systemImage: isAttached ? "checkmark" : "doc",
          iconTint: isAttached ? MacDesignTokens.Colors.accent : nil
        ) {
          runAttachmentPopoverAction { attachProjectFile(file) }
        }
        .disabled(isAttached || isAtAttachmentLimit)
      }
    }

    MacThemedPopoverActionRow(title: "Project Files", systemImage: "chevron.left") {
      attachmentPopoverPage = .main
    }

    MacThemedPopoverDivider()

    if projectFiles.count > 7 {
      ScrollView {
        rows
      }
      .frame(height: 220)
    } else {
      rows
    }
  }

  @ViewBuilder
  private var promptsPopoverContent: some View {
    let totalCount = projectPromptPresets.count + globalPromptPresets.count
    let showSectionHeaders = !projectPromptPresets.isEmpty && !globalPromptPresets.isEmpty
    let rows = VStack(alignment: .leading, spacing: 2) {
      if !projectPromptPresets.isEmpty {
        if showSectionHeaders {
          Text("Project")
            .font(.system(size: 10.5, weight: .semibold))
            .foregroundStyle(MacDesignTokens.Colors.textMuted)
            .padding(.horizontal, 8)
            .padding(.top, 2)
            .padding(.bottom, 1)
        }
        ForEach(projectPromptPresets) { preset in
          MacThemedPopoverActionRow(title: preset.name, systemImage: "text.bubble") {
            runAttachmentPopoverAction { applyPromptPreset(preset) }
          }
        }
      }

      if showSectionHeaders {
        MacThemedPopoverDivider()
      }

      if !globalPromptPresets.isEmpty {
        if showSectionHeaders {
          Text("Global")
            .font(.system(size: 10.5, weight: .semibold))
            .foregroundStyle(MacDesignTokens.Colors.textMuted)
            .padding(.horizontal, 8)
            .padding(.top, 2)
            .padding(.bottom, 1)
        }
        ForEach(globalPromptPresets) { preset in
          MacThemedPopoverActionRow(title: preset.name, systemImage: "globe") {
            runAttachmentPopoverAction { applyPromptPreset(preset) }
          }
        }
      }
    }

    MacThemedPopoverActionRow(title: "Prompts", systemImage: "chevron.left") {
      attachmentPopoverPage = .main
    }

    MacThemedPopoverDivider()

    if totalCount > 7 {
      ScrollView {
        rows
      }
      .frame(height: 220)
    } else {
      rows
    }

    MacThemedPopoverDivider()

    MacThemedPopoverActionRow(title: "Manage Prompts…", systemImage: "slider.horizontal.3") {
      runAttachmentPopoverAction {
        if let openGlobalPrompts {
          openGlobalPrompts()
        } else {
          settingsRouter.request(.ai, aiSheet: .prompts)
          openSettings()
        }
      }
    }
  }

  private func runAttachmentPopoverAction(_ action: () -> Void) {
    showingAttachmentPopover = false
    action()
  }

  private var targetButton: some View {
    MacComposerTargetPillButton(
      title: target == nil ? "Set Up Provider" : targetLabel,
      showsChevron: target != nil,
      isDisabled: isStreaming || isSending
    ) {
      editorFocused = false
      if target == nil {
        manageProviders()
      } else if isStarterTarget && providers.accounts.isEmpty {
        showingStarterInfoPopover.toggle()
      } else {
        showingTargetPopover.toggle()
      }
    }
    .popover(isPresented: $showingStarterInfoPopover, arrowEdge: .top) {
      if let starterPreview = chats.starterPreview {
        MacStarterPreviewInfoPopover(availability: starterPreview.availability) {
          showingStarterInfoPopover = false
          MacAppAnalytics.track(.connectProviderOpened, dimension: .starterInfo)
          manageProviders()
        }
      }
    }
    .popover(isPresented: $showingTargetPopover, arrowEdge: .top) {
      MacComposerModelPopover(
        providers: providers,
        initialTarget: target,
        maxOutputTokens: chats.effectiveOptions(for: conversationID).maxOutputTokens,
        manageProviders: {
          suppressComposerRefocusOnPopoverDismiss = true
          showingTargetPopover = false
          manageProviders()
        },
        onCommit: { newTarget in
          if conversationID == nil, let onApplyTargetOverride {
            return await onApplyTargetOverride(newTarget)
          }
          return await chats.applyTarget(newTarget, conversationID: conversationID)
        }
      )
    }
    .onChange(of: showingTargetPopover) { wasPresented, isPresented in
      if wasPresented && !isPresented {
        if suppressComposerRefocusOnPopoverDismiss {
          suppressComposerRefocusOnPopoverDismiss = false
        } else {
          editorFocused = true
        }
      }
    }
    .help(target == nil ? "Set up a provider" : "Change model or reasoning (\(targetDetails))")
    .accessibilityLabel("Change provider, model, and reasoning")
    .accessibilityValue(targetDetails)
  }

  private var sendButton: some View {
    MacComposerSendButton(
      isStreaming: isStreaming,
      isSending: isSending,
      canSend: canSend
    ) {
      if isStreaming {
        Task { await chats.stop(conversationID) }
      } else {
        submit()
      }
    }
  }

  private var modelLabel: String {
    guard let target else { return "No model" }
    return selectedModel?.displayName ?? target.modelID.rawValue
  }

  private var accountLabel: String {
    selectedAccount?.label ?? "Provider"
  }

  private var targetDetails: String {
    guard target != nil else { return "No provider configured" }
    if isStarterTarget {
      let badge = chats.starterPreview?.badgeText ?? "Free"
      return "\(StarterPreviewTarget.providerDisplayName) · \(StarterPreviewTarget.modelDisplayName) · \(badge)"
    }
    return "\(accountLabel) · \(modelLabel)"
  }

  private var targetLabel: String {
    guard let target else { return "No model" }
    if isStarterTarget {
      let badge = chats.starterPreview?.badgeText ?? "Free"
      return "\(StarterPreviewTarget.modelDisplayName) · \(badge)"
    }
    let providerID = selectedAccount?.providerID ?? selectedAccount?.kind.defaultProviderID
      ?? ProviderID(rawValue: target.modelID.rawValue)
    return MacTargetLabelFormatter.make(
      providerID: providerID,
      providerName: accountLabel,
      modelName: selectedModel?.displayName ?? target.modelID.rawValue,
      modelID: target.modelID.rawValue,
      supportedParameters: selectedModel?.supportedParameters ?? [],
      reasoning: target.reasoning,
      capabilities: ModelCapabilityResolver.resolve(kind: selectedAccount?.kind ?? .openAICompatible,
        modelID: target.modelID, model: selectedModel)
    )
  }

  private func submit() {
    let text = draftBinding.wrappedValue.trimmingCharacters(in: .whitespacesAndNewlines)
    guard (!text.isEmpty || !attachments.isEmpty),
      target != nil,
      !hasConfigurationIssue,
      attachmentCompatibilityWarning == nil,
      !isStreaming,
      !isSending,
      !isImportingAttachments,
      !voiceController.isActive
    else { return }
    send(text, attachments)
  }

  private func applyPromptPreset(_ preset: ProjectPromptPreset) {
    guard let merged = MacComposerSupport.mergedPromptText(
      current: draftBinding.wrappedValue,
      presetPrompt: preset.prompt
    ) else { return }
    draftBinding.wrappedValue = merged
    editorFocused = true
  }

  private func importURLs(_ urls: [URL]) {
    guard !isAttachmentEditingDisabled else { return }
    guard urls.count <= remainingAttachmentSlots else {
      chats.errorMessage = "A message can include at most \(MacAttachmentImporter.maximumCount) attachments."
      return
    }
    runAttachmentImport {
      do {
        return try await MacAttachmentImporter.importURLs(urls)
      } catch {
        MacAppAnalytics.reportError(
          operation: "attach_url_import",
          component: "attachments",
          error: error
        )
        chats.errorMessage = error.localizedDescription
        return nil
      }
    }
  }

  private func importImages(_ images: [MacDroppedImage]) {
    guard !isAttachmentEditingDisabled else { return }
    guard images.count <= remainingAttachmentSlots else {
      chats.errorMessage = "A message can include at most \(MacAttachmentImporter.maximumCount) attachments."
      return
    }
    runAttachmentImport {
      do {
        return try await MacAttachmentImporter.importDroppedImages(images)
      } catch {
        MacAppAnalytics.reportError(
          operation: "attach_drop_img",
          component: "attachments",
          error: error
        )
        chats.errorMessage = error.localizedDescription
        return nil
      }
    }
  }

  private func importPasteboard() {
    guard !isAttachmentEditingDisabled else { return }
    guard !isAtAttachmentLimit else {
      chats.errorMessage = "A message can include at most \(MacAttachmentImporter.maximumCount) attachments."
      return
    }
    runAttachmentImport {
      do {
        return try await MacAttachmentImporter.importPasteboard()
      } catch {
        MacAppAnalytics.reportError(
          operation: "attach_pasteboard",
          component: "attachments",
          error: error
        )
        chats.errorMessage = error.localizedDescription
        return nil
      }
    }
  }

  private func attachProjectFile(_ file: ProjectFile) {
    guard !isAttachmentEditingDisabled, !attachments.contains(where: { $0.id == file.id }) else { return }
    guard !isAtAttachmentLimit else {
      chats.errorMessage = "A message can include at most \(MacAttachmentImporter.maximumCount) attachments."
      return
    }
    runAttachmentImport {
      if let attachment = await workspace.attachment(for: file) {
        return [attachment]
      }
      if let error = workspace.consumeErrorMessage() {
        chats.errorMessage = error
      }
      return nil
    }
  }
}

private struct MacComposerPlusButtonLabel: View {
  let isImporting: Bool
  let isDisabled: Bool

  @State private var isHovered = false

  var body: some View {
    Group {
      if isImporting {
        ProgressView()
          .controlSize(.small)
      } else {
        Image(systemName: "plus")
          .font(.system(size: 16, weight: .regular))
          .foregroundStyle(
            isHovered && !isDisabled
              ? MacDesignTokens.Colors.textPrimary
              : MacDesignTokens.Colors.textMuted
          )
      }
    }
    .frame(width: 34, height: 34)
    .background(
      Color.primary.opacity(isHovered && !isDisabled ? MacDesignTokens.Control.hoverOpacity : 0),
      in: Circle()
    )
    .contentShape(Circle())
    .onHover { isHovered = $0 }
    .animation(.easeOut(duration: MacDesignTokens.Control.interactionDuration), value: isHovered)
  }
}

private struct MacComposerTargetPillButton: View {
  let title: String
  let showsChevron: Bool
  let isDisabled: Bool
  let action: () -> Void

  @State private var isHovered = false

  var body: some View {
    Button(action: action) {
      HStack(spacing: 5) {
        Text(title)
          .font(.system(size: 12, weight: .semibold))
          .foregroundStyle(MacDesignTokens.Colors.textPrimary)
          .lineLimit(1)
          .minimumScaleFactor(0.85)
        if showsChevron {
          Image(systemName: "chevron.up.chevron.down")
            .font(.system(size: 9, weight: .semibold))
            .foregroundStyle(MacDesignTokens.Colors.textMuted)
        }
      }
      .padding(.horizontal, 10)
      .frame(height: 26)
      .background(
        Color.primary.opacity(isHovered && !isDisabled ? 0.065 : 0.025),
        in: Capsule()
      )
      .overlay {
        Capsule()
          .stroke(
            isHovered && !isDisabled
              ? MacDesignTokens.Colors.accent.opacity(0.45)
              : MacDesignTokens.Colors.separator.opacity(0.95),
            lineWidth: 0.75
          )
      }
      .contentShape(Capsule())
    }
    .buttonStyle(.plain)
    .disabled(isDisabled)
    .opacity(isDisabled ? MacDesignTokens.Control.disabledOpacity : 1)
    .onHover { isHovered = $0 }
    .animation(.easeOut(duration: MacDesignTokens.Control.interactionDuration), value: isHovered)
  }
}

private struct MacComposerVoiceButton: View {
  let isDisabled: Bool
  let action: () -> Void

  @State private var isHovered = false

  var body: some View {
    Button(action: action) {
      Image(systemName: "mic.fill")
        .font(.system(size: 13.5, weight: .semibold))
        .foregroundStyle(
          isHovered && !isDisabled
            ? MacDesignTokens.Colors.textPrimary
            : MacDesignTokens.Colors.textMuted
        )
        .frame(width: 34, height: 34)
        .background(
          Color.primary.opacity(isHovered && !isDisabled ? MacDesignTokens.Control.hoverOpacity : 0),
          in: Circle()
        )
        .contentShape(Circle())
    }
    .buttonStyle(.plain)
    .disabled(isDisabled)
    .opacity(isDisabled ? MacDesignTokens.Control.disabledOpacity : 1)
    .onHover { isHovered = $0 }
    .animation(.easeOut(duration: MacDesignTokens.Control.interactionDuration), value: isHovered)
    .help("Voice input (⇧⌘M)")
    .accessibilityLabel("Voice input")
    .accessibilityHint("Starts dictating into the message composer")
  }
}

private struct MacComposerSendButton: View {
  let isStreaming: Bool
  let isSending: Bool
  let canSend: Bool
  let action: () -> Void

  @State private var isHovered = false

  private var isInteractive: Bool {
    isStreaming || (canSend && !isSending)
  }

  private var fillOpacity: Double {
    if isSending { return 0.72 }
    guard isInteractive else { return 0.34 }
    return isHovered ? 0.86 : 0.96
  }

  var body: some View {
    Button(action: action) {
      Group {
        if isSending && !isStreaming {
          ProgressView()
            .controlSize(.small)
            .tint(.white)
        } else {
          Image(systemName: isStreaming ? "stop.fill" : "arrow.up")
            .font(.system(size: 13, weight: .bold))
            .foregroundStyle(.white)
        }
      }
      .frame(width: 34, height: 34)
      .background(
        MacDesignTokens.Colors.accent.opacity(fillOpacity),
        in: Circle()
      )
      .contentShape(Circle())
    }
    .buttonStyle(.plain)
    .disabled(!isInteractive)
    .onHover { isHovered = $0 }
    .animation(.easeOut(duration: MacDesignTokens.Control.interactionDuration), value: isHovered)
    .help(
      isStreaming
        ? "Stop response (⌘.)"
        : (isSending ? "Sending…" : "Send message (Return)")
    )
    .accessibilityLabel(
      isStreaming ? "Stop response" : (isSending ? "Sending message" : "Send message")
    )
    .accessibilityHint(
      isStreaming ? "Stops the current model response" : "Sends the current message and attachments"
    )
  }
}

struct MacThemedActionPopoverContainer<Content: View>: View {
  var minWidth: CGFloat = 214
  var maxWidth: CGFloat? = nil
  @ViewBuilder let content: () -> Content

  var body: some View {
    VStack(alignment: .leading, spacing: 2) {
      content()
    }
    .padding(6)
    .frame(minWidth: minWidth, maxWidth: maxWidth, alignment: .leading)
    .background(MacDesignTokens.Colors.surface)
  }
}

struct MacThemedPopoverDivider: View {
  var body: some View {
    Rectangle()
      .fill(MacDesignTokens.Colors.separator.opacity(0.75))
      .frame(height: 1)
      .padding(.horizontal, 6)
      .padding(.vertical, 4)
  }
}

struct MacThemedPopoverActionRow: View {
  let title: String
  var subtitle: String? = nil
  let systemImage: String
  var isDestructive: Bool = false
  var iconTint: Color? = nil
  var isSelected: Bool = false
  var showsDisclosureChevron: Bool = false
  let action: () -> Void

  var body: some View {
    Button(action: action) {
      MacThemedPopoverActionRowLabel(
        title: title,
        subtitle: subtitle,
        systemImage: systemImage,
        isDestructive: isDestructive,
        iconTint: iconTint,
        isSelected: isSelected,
        showsDisclosureChevron: showsDisclosureChevron
      )
    }
    .buttonStyle(.plain)
  }
}

private struct MacThemedPopoverToggleRow: View {
  let title: String
  var subtitle: String? = nil
  let systemImage: String
  var iconTint: Color? = nil
  @Binding var isOn: Bool

  @Environment(\.isEnabled) private var isEnabled
  @State private var isHovered = false

  private var hasSubtitle: Bool {
    guard let subtitle else { return false }
    return !subtitle.isEmpty
  }

  var body: some View {
    HStack(spacing: 8) {
      Button {
        isOn.toggle()
      } label: {
        HStack(spacing: 8) {
          Image(systemName: systemImage)
            .font(.system(size: 12, weight: .medium))
            .foregroundStyle(iconColor)
            .frame(width: 16, alignment: .center)

          VStack(alignment: .leading, spacing: 1) {
            Text(title)
              .font(.system(size: 12.5, weight: .medium))
              .foregroundStyle(MacDesignTokens.Colors.textPrimary)
              .lineLimit(1)
              .truncationMode(.tail)

            if let subtitle, !subtitle.isEmpty {
              Text(subtitle)
                .font(.system(size: 10.5, weight: .regular))
                .foregroundStyle(MacDesignTokens.Colors.textMuted)
                .lineLimit(1)
                .truncationMode(.tail)
            }
          }

          Spacer(minLength: 4)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .contentShape(Rectangle())
      }
      .buttonStyle(.plain)
      .accessibilityHidden(true)

      Toggle(title, isOn: $isOn)
        .labelsHidden()
        .toggleStyle(.switch)
        .controlSize(.mini)
        .tint(MacDesignTokens.Colors.accent)
        .accessibilityLabel(title)
        .accessibilityHint(subtitle ?? "")
    }
    .padding(.horizontal, 8)
    .padding(.vertical, hasSubtitle ? 5 : 0)
    .frame(minHeight: hasSubtitle ? 36 : 28)
    .frame(maxWidth: .infinity, alignment: .leading)
    .background(backgroundColor, in: RoundedRectangle(cornerRadius: 6, style: .continuous))
    .contentShape(Rectangle())
    .opacity(isEnabled ? 1 : MacDesignTokens.Control.disabledOpacity)
    .onHover { isHovered = $0 }
    .animation(.easeOut(duration: MacDesignTokens.Control.interactionDuration), value: isHovered)
  }

  private var iconColor: Color {
    if let iconTint { return iconTint }
    return isHovered && isEnabled ? MacDesignTokens.Colors.accent : MacDesignTokens.Colors.textMuted
  }

  private var backgroundColor: Color {
    guard isHovered && isEnabled else { return .clear }
    return MacDesignTokens.Colors.selection.opacity(0.75)
  }
}

struct MacThemedPopoverActionRowLabel: View {
  let title: String
  var subtitle: String? = nil
  let systemImage: String
  var isDestructive: Bool = false
  var iconTint: Color? = nil
  var isSelected: Bool = false
  var showsDisclosureChevron: Bool = false

  @Environment(\.isEnabled) private var isEnabled
  @State private var isHovered = false

  private var hasSubtitle: Bool {
    guard let subtitle else { return false }
    return !subtitle.isEmpty
  }

  var body: some View {
    HStack(spacing: 8) {
      Image(systemName: systemImage)
        .font(.system(size: 12, weight: .medium))
        .foregroundStyle(iconColor)
        .frame(width: 16, alignment: .center)

      VStack(alignment: .leading, spacing: 1) {
        Text(title)
          .font(.system(size: 12.5, weight: .medium))
          .foregroundStyle(textColor)
          .lineLimit(1)
          .truncationMode(.tail)

        if let subtitle, !subtitle.isEmpty {
          Text(subtitle)
            .font(.system(size: 10.5, weight: .regular))
            .foregroundStyle(MacDesignTokens.Colors.textMuted)
            .lineLimit(1)
            .truncationMode(.tail)
        }
      }

      Spacer(minLength: 4)

      if isSelected {
        Image(systemName: "checkmark")
          .font(.system(size: 10.5, weight: .semibold))
          .foregroundStyle(MacDesignTokens.Colors.accent)
      } else if showsDisclosureChevron {
        Image(systemName: "chevron.right")
          .font(.system(size: 10, weight: .semibold))
          .foregroundStyle(MacDesignTokens.Colors.textMuted)
      }
    }
    .padding(.horizontal, 8)
    .padding(.vertical, hasSubtitle ? 5 : 0)
    .frame(minHeight: hasSubtitle ? 36 : 28)
    .frame(maxWidth: .infinity, alignment: .leading)
    .background(backgroundColor, in: RoundedRectangle(cornerRadius: 6, style: .continuous))
    .contentShape(Rectangle())
    .opacity(isEnabled ? 1 : MacDesignTokens.Control.disabledOpacity)
    .onHover { isHovered = $0 }
    .animation(.easeOut(duration: MacDesignTokens.Control.interactionDuration), value: isHovered)
  }

  private var iconColor: Color {
    if isDestructive { return .red }
    if let iconTint { return iconTint }
    return isHovered && isEnabled ? MacDesignTokens.Colors.accent : MacDesignTokens.Colors.textMuted
  }

  private var textColor: Color {
    if isDestructive { return .red }
    return MacDesignTokens.Colors.textPrimary
  }

  private var backgroundColor: Color {
    guard isHovered && isEnabled else { return .clear }
    return isDestructive ? Color.red.opacity(0.10) : MacDesignTokens.Colors.selection.opacity(0.75)
  }
}

private struct MacTranscriptActivityKey: EnvironmentKey {
  static let defaultValue = true
}

private struct MacTranscriptContentWidthKey: EnvironmentKey {
  static let defaultValue: CGFloat = 0
}

extension EnvironmentValues {
  var macTranscriptIsActive: Bool {
    get { self[MacTranscriptActivityKey.self] }
    set { self[MacTranscriptActivityKey.self] = newValue }
  }

  var macTranscriptContentWidth: CGFloat {
    get { self[MacTranscriptContentWidthKey.self] }
    set { self[MacTranscriptContentWidthKey.self] = newValue }
  }
}

