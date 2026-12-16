import AppFoundation
import BYOKchatProviderCore
import Foundation
import SwiftUI
import UIKit

nonisolated enum ChatMessageWindowPolicy {
  static let initialVisibleCount = 30
  static let loadMoreBatchSize = 30
  static let searchContextAbove = 15

  /// Returns the tail slice of messages to mount in the timeline `List`,
  /// expanding automatically to include a search-result target with context.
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

/// Non-observable scroll bookkeeping box held by `ChatView` so high-frequency
/// scroll geometry and phase callbacks do not invalidate the SwiftUI view tree.
@MainActor
final class ChatScrollCoordinator {
  var isNearBottom = true
  var followsLatest = true
  var isUserDraggingTimeline = false
  var isProgrammaticScroll = false
  var isAnimatedProgrammaticScroll = false
  var programmaticScrollGeneration = 0
  var latestGeometry: ChatTimelineGeometry?

  func reset(followsLatest: Bool) {
    isNearBottom = true
    self.followsLatest = followsLatest
    isUserDraggingTimeline = false
    isProgrammaticScroll = false
    isAnimatedProgrammaticScroll = false
    programmaticScrollGeneration &+= 1
  }
}

nonisolated struct ChatTimelineGeometry: Equatable, Sendable {
  let contentHeight: CGFloat
  let containerHeight: CGFloat
  let needsBottomPin: Bool
  let isNearBottom: Bool

  static func shouldContinueBottomSettle(
    geometry: ChatTimelineGeometry?,
    previousContentHeight: CGFloat,
    isNearBottom: Bool
  ) -> Bool {
    guard let geometry else { return true }
    if geometry.needsBottomPin || !geometry.isNearBottom || !isNearBottom { return true }
    return geometry.contentHeight > previousContentHeight + 1
  }
}

private extension View {
  func chatTimelineRow() -> some View {
    listRowInsets(EdgeInsets(top: 12, leading: 20, bottom: 12, trailing: 20))
      .listRowSeparator(.hidden)
      .listRowBackground(Color.clear)
  }
}

extension ChatView {
  private static let bottomAnchorID = "chat.timeline.bottom"
  var freshChatContent: some View {
    emptyChatContainer {
      emptyStateContent
    }
    .safeAreaInset(edge: .bottom, spacing: 0) {
      freshChatComposer
    }
  }

  @ViewBuilder
  func chatContent(_ conversation: ChatConversation) -> some View {
    let isUntouched = conversation.messages.isEmpty && !chats.isGenerating(conversation.id)
    let searchableMessages = isSearchingInChat
      ? conversation.messages.map { chats.displayMessage($0) }
      : []
    let findIndex = isSearchingInChat
      ? ChatInChatFindSupport.search(query: inChatFindQuery, in: searchableMessages)
      : .empty
    let clampedFindIndex: Int? = findIndex.matches.isEmpty
      ? nil
      : min(max(activeFindMatchIndex, 0), findIndex.matches.count - 1)
    let activeFindMatch = clampedFindIndex.map { findIndex.matches[$0] }
    let showSnippetsOverlay =
      isSearchingInChat
      && !isUntouched
      && isShowingFindSnippets
      && !findIndex.query.isEmpty
    let activeTranscriptFindQuery =
      (isSearchingInChat && !showSnippetsOverlay) ? findIndex.query : ""
    let activeTranscriptFindMatch =
      (isSearchingInChat && !showSnippetsOverlay) ? activeFindMatch : nil

    Group {
      if isUntouched {
        emptyChatContainer {
          existingEmptyState(conversation)
        }
      } else {
        scrollViewContent(
          conversation,
          findQuery: activeTranscriptFindQuery,
          activeFindMatch: activeTranscriptFindMatch
        )
        .overlay(alignment: .bottom) {
          if showJumpToLatest && !isSearchingInChat {
            jumpToLatestButton
              .padding(.bottom, 6)
          }
        }
        .overlay {
          if showSnippetsOverlay {
            ChatInChatFindSnippetsView(
              query: findIndex.query,
              matches: findIndex.matches,
              activeIndex: clampedFindIndex,
              onSelect: { index in
                selectInChatFindMatch(
                  at: index,
                  in: findIndex,
                  messages: searchableMessages
                )
              },
              onDismissKeyboard: dismissKeyboard
            )
            .transition(.opacity)
          }
        }
      }
    }
    .safeAreaInset(edge: .bottom, spacing: 0) {
      if isSearchingInChat && !isUntouched {
        ChatInChatFindBar(
          query: $inChatFindQuery,
          focusToken: inChatFindFocusToken,
          activeIndex: clampedFindIndex,
          totalMatches: findIndex.totalMatches,
          onFocusSearch: {
            if !isShowingFindSnippets {
              isShowingFindSnippets = true
            }
          },
          onSubmitSearch: {
            if showSnippetsOverlay, let clampedFindIndex {
              selectInChatFindMatch(
                at: clampedFindIndex,
                in: findIndex,
                messages: searchableMessages
              )
            } else {
              advanceInChatFind(delta: 1, in: findIndex, messages: searchableMessages)
            }
          },
          onPrevious: {
            advanceInChatFind(delta: -1, in: findIndex, messages: searchableMessages)
          },
          onNext: {
            advanceInChatFind(delta: 1, in: findIndex, messages: searchableMessages)
          },
          onClose: closeInChatFind
        )
      } else {
        chatComposer(for: conversation, isGenerating: !isUntouched && chats.isGenerating(conversationID))
      }
    }
    .onChange(of: inChatFindQuery) { _, _ in
      activeFindMatchIndex = 0
      isShowingFindSnippets = true
      findScrollTarget = nil
    }
  }

  private func emptyChatContainer<Content: View>(
    @ViewBuilder content: @escaping () -> Content
  ) -> some View {
    GeometryReader { geometry in
      ScrollView(.vertical) {
        VStack(spacing: 0) {
          content()
            .padding(.horizontal, 24)
            .padding(.vertical, 16)
        }
        .frame(maxWidth: .infinity, minHeight: geometry.size.height, alignment: .center)
      }
      .scrollIndicators(.hidden)
      .scrollBounceBehavior(.basedOnSize)
      .scrollDismissesKeyboard(.interactively)
      .contentShape(Rectangle())
      .onTapGesture {
        dismissKeyboard()
      }
    }
  }

  private var freshChatComposer: some View {
    let takePhotoAction: (() -> Void)? = CameraAuthorizationSupport.isCameraAvailable
      ? { openCamera() }
      : nil
    let openPromptsAction: (() -> Void)? = appModel != nil
      ? { showPromptsPicker = true }
      : nil
    return ChatInputComposer(
      draft: $draft,
      attachments: pendingAttachments,
      activity: .idle,
      isImportingAttachments: isImportingAttachments,
      canSend: false,
      targetSummary: "Set Up Provider",
      targetDetails: "Set up a provider connection",
      openTarget: { showConnections = true },
      takePhoto: takePhotoAction,
      pickPhoto: openPhotoPicker,
      pickFile: openFileImporter,
      pickFromLibrary: { openLibraryPicker() },
      openPrompts: openPromptsAction,
      projectFiles: project?.projectFiles ?? [],
      attachProjectFile: { file in
        Task { @MainActor in
          await self.attachProjectFile(file)
        }
      },
      removeAttachment: removePendingAttachment,
      send: { showConnections = true }
    )
  }

  private var jumpToLatestButton: some View {
    Button {
      scrollCoordinator.followsLatest = true
      scrollCoordinator.isUserDraggingTimeline = false
      showJumpToLatest = false
      scrollToBottom()
    } label: {
      Image(systemName: "arrow.down")
        .font(.system(size: 13, weight: .semibold))
        .foregroundStyle(theme.secondaryForegroundColor)
        .frame(width: 32, height: 32)
        .glassEffect(.clear, in: Circle())
        .overlay(Circle().stroke(.primary.opacity(0.08), lineWidth: 0.5))
        .shadow(color: .black.opacity(0.06), radius: 6, y: 2)
        .frame(width: 44, height: 44)
        .contentShape(Rectangle())
    }
    .buttonStyle(.plain)
    .zIndex(10)
    .accessibilityLabel("Scroll to bottom of chat")
  }

  private func chatComposer(for conversation: ChatConversation, isGenerating: Bool) -> some View {
    let isStarter = StarterPreviewTarget.isStarterConversation(conversation)
    let canSend = configurationIssue(conversation) == nil && chats.canSend(conversation.id)
    let projectFiles = projects.project(for: conversationID)?.projectFiles ?? []
    let takePhotoAction: (() -> Void)? = CameraAuthorizationSupport.isCameraAvailable
      ? { openCamera() }
      : nil
    let openPromptsAction: (() -> Void)? = appModel != nil
      ? { showPromptsPicker = true }
      : nil
    let activeAccount = providers.accounts.first { $0.id == conversation.accountID }
    let activeCapabilities: ResolvedModelCapabilities? = {
      guard !conversation.modelID.rawValue.isEmpty, activeAccount != nil else { return nil }
      return providers.capabilities(accountID: conversation.accountID, modelID: conversation.modelID)
    }()
    let hasActiveClientTools: Bool = {
      let config = mcp.chatConfiguration(for: conversation.id)
      return mcp.servers.contains { server in
        server.isEnabled
          && config.isServerEnabled(server.id)
          && mcp.tools(for: server.id).contains { config.policy(for: $0.exposedName) != .disabled }
      }
    }()
    let webSearchSupported: Bool = {
      guard !isStarter, let activeAccount, let activeCapabilities else { return false }
      guard activeCapabilities[.webSearch] == .supported else { return false }
      if hasActiveClientTools,
        !ModelCapabilityResolver.allowsWebSearchWithFunctionTools(
          kind: activeAccount.kind,
          modelID: conversation.modelID
        )
      {
        return false
      }
      return true
    }()
    let webSearchSubtitle: String = {
      guard !isStarter, let activeAccount else {
        return "Connect a supported provider"
      }
      return ModelCapabilityResolver.webSearchMenuSubtitle(
        kind: activeAccount.kind,
        modelID: conversation.modelID,
        capabilities: activeCapabilities,
        hasActiveClientTools: hasActiveClientTools
      )
    }()
    let webSearchControl = ChatComposerWebSearchControl(
      isEnabled: conversation.options.webSearch?.enabled == true,
      isSupported: webSearchSupported,
      subtitle: webSearchSubtitle,
      toggle: { enabled in
        Task { @MainActor in
          _ = await chats.setWebSearchEnabled(enabled, conversationID: conversation.id)
        }
      }
    )

    return ChatInputComposer(
      draft: $draft,
      attachments: pendingAttachments,
      isGenerating: isGenerating,
      isImportingAttachments: isImportingAttachments,
      canSend: canSend,
      conversation: conversation,
      providers: providers,
      starterBadgeText: appModel?.starterPreview.badgeText,
      openChatSettings: {
        if isStarter && providers.accounts.isEmpty {
          showStarterPreviewInfo = true
        } else {
          showTargetSettings = true
        }
      },
      takePhoto: takePhotoAction,
      pickPhoto: openPhotoPicker,
      pickFile: openFileImporter,
      pickFromLibrary: { openLibraryPicker() },
      openPrompts: openPromptsAction,
      webSearch: webSearchControl,
      openTools: { showToolSettings = true },
      projectFiles: projectFiles,
      attachProjectFile: { file in
        Task { @MainActor in
          await self.attachProjectFile(file)
        }
      },
      removeAttachment: removePendingAttachment,
      send: send,
      stop: {
        Task { @MainActor in
          await chats.stop(conversationID)
        }
      }
    )
  }

  private func scrollViewContent(
    _ conversation: ChatConversation,
    findQuery: String,
    activeFindMatch: ChatInChatFindMatch?
  ) -> some View {
    let activeFindMessageID = activeFindMatch?.messageID
    let isGenerating = chats.isGenerating(conversationID)
    let canMutateConversation = configurationIssue(conversation) == nil && chats.canSend(conversation.id)
    let approvals = mcp.pendingApprovals(for: conversationID)
    let approvalCallIDs = Set(approvals.map(\.callID))
    let elicitations = mcp.pendingElicitations(for: conversationID)
    let activeTools = chats.activeToolCalls(for: conversationID)

    let allMessages = conversation.messages
    let targetMessageID = findScrollTarget?.messageID ?? activeFindMessageID ?? initialScrollMessageID
    let targetIndex = targetMessageID.flatMap { targetID in
      allMessages.firstIndex { $0.id == targetID }
    }
    let visibleRange = ChatMessageWindowPolicy.visibleRange(
      totalCount: allMessages.count,
      visibleCount: visibleMessageLimit,
      targetMessageIndex: targetIndex
    )
    let visibleMessages = allMessages[visibleRange]
    let hiddenEarlierCount = visibleRange.lowerBound
    let latestAssistantMessageID = allMessages.last(where: { $0.role == .assistant })?.id
    let accountsByID = Dictionary(
      providers.accounts.map { ($0.id, $0) },
      uniquingKeysWith: { first, _ in first }
    )

    let bottomBanners = conversationBottomBanners(
      for: conversation,
      isGenerating: isGenerating,
      latestDisplayedMessage: visibleMessages.last.map { chats.displayMessage($0) }
    )

    // Use a plain List (UICollectionView-backed) rather than ScrollView + LazyVStack:
    // UICollectionView recycles self-sizing variable-height Markdown cells reliably,
    // never lands in an unrealized blank viewport on open, and resolves scrollTo(id)
    // across arbitrarily tall chats.
    return ScrollViewReader { proxy in
      List {
        if hiddenEarlierCount > 0 {
          loadEarlierMessagesButton(
            hiddenCount: hiddenEarlierCount,
            allMessages: allMessages,
            currentStartIndex: visibleRange.lowerBound,
            anchorMessageID: visibleMessages.first?.id
          )
          .chatTimelineRow()
        }

        ForEach(visibleMessages) { stored in
          let displayed = chats.displayMessage(stored)
          let isLatest = stored.id == latestAssistantMessageID
          let isActiveFindMessage = activeFindMessageID == stored.id
          ChatMessageView(
            message: displayed,
            accountLabel: stored.accountID.flatMap { accountsByID[$0]?.label },
            failureContext: failureContextLabel(for: stored, accountsByID: accountsByID),
            canEdit: stored.role == .user
              && !isGenerating
              && canMutateConversation,
            isLatestAssistant: isLatest,
            canRegenerate: isLatest
              && !isGenerating
              && canMutateConversation,
            conversationID: conversationID,
            library: library,
            onLibraryError: handleLibraryError,
            loadThumbnail: chats.attachmentThumbnail,
            onOpenAttachment: openAttachment,
            hasActiveToolCalls: isLatest && !activeTools.isEmpty,
            toolDisplayName: { mcp.toolDisplayName($0) },
            findQuery: findQuery,
            activeFindOccurrence: isActiveFindMessage ? activeFindMatch?.occurrenceInMessage : nil,
            edit: {
              editText = stored.content
              editTarget = stored
            },
            regenerate: regenerate,
            copy: { UIPasteboard.general.string = displayed.content }
          )
          .padding(.leading, isActiveFindMessage ? 10 : 0)
          .overlay(alignment: .leading) {
            if isActiveFindMessage {
              RoundedRectangle(cornerRadius: 1.5, style: .continuous)
                .fill(theme.accentColor)
                .frame(width: 3)
                .padding(.vertical, 2)
                .accessibilityHidden(true)
            }
          }
          .contentShape(Rectangle())
          .onTapGesture {
            dismissKeyboard()
          }
          .id(stored.id)
          .chatTimelineRow()
        }

        ForEach(approvals) { request in
          MCPToolApprovalCard(request: request) { decision in
            Task { @MainActor in
              await mcp.resolveApproval(request.id, decision: decision)
            }
          }
          .contentShape(Rectangle())
          .onTapGesture {
            dismissKeyboard()
          }
          .chatTimelineRow()
        }

        ForEach(elicitations) { request in
          MCPElicitationCard(request: request) { decision in
            Task { @MainActor in
              await mcp.resolveElicitation(request.id, decision: decision)
            }
          }
          .contentShape(Rectangle())
          .onTapGesture {
            dismissKeyboard()
          }
          .chatTimelineRow()
        }

        ForEach(activeTools) { call in
          MCPToolRunningCard(
            call: call,
            displayName: mcp.toolDisplayName(call.name),
            isWaitingForApproval: approvalCallIDs.contains(call.id)
          )
          .frame(maxWidth: .infinity, alignment: .leading)
          .contentShape(Rectangle())
          .onTapGesture {
            dismissKeyboard()
          }
          .chatTimelineRow()
        }

        if !bottomBanners.isEmpty {
          ChatBottomBannerView(banners: bottomBanners)
            .contentShape(Rectangle())
            .onTapGesture {
              dismissKeyboard()
            }
            .listRowInsets(EdgeInsets(top: 4, leading: 0, bottom: 12, trailing: 0))
            .listRowSeparator(.hidden)
            .listRowBackground(Color.clear)
        }

        Color.clear
          .frame(height: 1)
          .id(Self.bottomAnchorID)
          .listRowInsets(EdgeInsets())
          .listRowSeparator(.hidden)
          .listRowBackground(Color.clear)
      }
      .listStyle(.plain)
      .scrollContentBackground(.hidden)
      .environment(\.defaultMinListRowHeight, 1)
      .contentMargins(.top, 2, for: .scrollContent)
      .contentMargins(.bottom, 6, for: .scrollContent)
      .opacity(hasCompletedInitialScroll ? 1 : 0)
      .defaultScrollAnchor(
        initialScrollMessageID == nil ? UnitPoint.bottom : nil,
        for: .initialOffset
      )
      .scrollDismissesKeyboard(.interactively)
      .onScrollPhaseChange { _, newPhase in
        switch newPhase {
        case .tracking, .interacting, .decelerating:
          if !hasCompletedInitialScroll {
            hasCompletedInitialScroll = true
          }
          scrollCoordinator.isProgrammaticScroll = false
          scrollCoordinator.isAnimatedProgrammaticScroll = false
          scrollCoordinator.isUserDraggingTimeline = true
          if !scrollCoordinator.isNearBottom {
            scrollCoordinator.followsLatest = false
            if !showJumpToLatest { showJumpToLatest = true }
          }
        case .idle:
          let wasUserDriven = scrollCoordinator.isUserDraggingTimeline
          scrollCoordinator.isUserDraggingTimeline = false
          scrollCoordinator.isProgrammaticScroll = false
          scrollCoordinator.isAnimatedProgrammaticScroll = false
          if scrollCoordinator.isNearBottom {
            scrollCoordinator.followsLatest = true
            if showJumpToLatest { showJumpToLatest = false }
          } else if wasUserDriven || !chats.isGenerating(conversationID) {
            scrollCoordinator.followsLatest = false
            if !showJumpToLatest { showJumpToLatest = true }
          }
        case .animating:
          // Non-programmatic animating transitions include status-bar tap to top
          // and VoiceOver scroll; treat them as user-driven so auto-follow pauses.
          if !scrollCoordinator.isProgrammaticScroll {
            scrollCoordinator.isUserDraggingTimeline = true
            if !scrollCoordinator.isNearBottom {
              scrollCoordinator.followsLatest = false
              if !showJumpToLatest { showJumpToLatest = true }
            }
          } else {
            scrollCoordinator.isUserDraggingTimeline = false
          }
        @unknown default:
          break
        }
      }
      .onScrollGeometryChange(for: ChatTimelineGeometry.self) { geometry in
        let distanceFromBottom = max(0, geometry.contentSize.height - geometry.visibleRect.maxY)
        return ChatTimelineGeometry(
          contentHeight: geometry.contentSize.height,
          containerHeight: geometry.containerSize.height,
          needsBottomPin: distanceFromBottom > 2,
          isNearBottom: distanceFromBottom <= 28
        )
      } action: { oldGeometry, newGeometry in
        scrollCoordinator.latestGeometry = newGeometry
        scrollCoordinator.isNearBottom = newGeometry.isNearBottom
        if newGeometry.isNearBottom {
          scrollCoordinator.followsLatest = true
          if showJumpToLatest { showJumpToLatest = false }
        } else if hasCompletedInitialScroll && scrollCoordinator.isUserDraggingTimeline {
          scrollCoordinator.followsLatest = false
          if !showJumpToLatest { showJumpToLatest = true }
        }
        guard hasCompletedInitialScroll,
          !isSearchingInChat,
          scrollCoordinator.followsLatest,
          !scrollCoordinator.isUserDraggingTimeline,
          !scrollCoordinator.isProgrammaticScroll,
          !scrollCoordinator.isAnimatedProgrammaticScroll,
          newGeometry.needsBottomPin
        else { return }

        if newGeometry.contentHeight > oldGeometry.contentHeight + 0.5,
          chats.isGenerating(conversationID)
        {
          performScrollToBottom(using: proxy, animated: false)
        } else if newGeometry.containerHeight < oldGeometry.containerHeight - 0.5 {
          performScrollToBottom(using: proxy, animated: false)
        }
      }
      .task(id: pendingEarlierAnchorID) {
        guard let anchorID = pendingEarlierAnchorID else { return }
        await Task.yield()
        guard !Task.isCancelled else { return }
        scrollCoordinator.isProgrammaticScroll = true
        proxy.scrollTo(anchorID, anchor: .top)
        await Task.yield()
        scrollCoordinator.isProgrammaticScroll = false
        pendingEarlierAnchorID = nil
      }
      .task(id: scrollToBottomRequest) {
        guard scrollToBottomRequest.id > 0 else { return }
        await Task.yield()
        guard !Task.isCancelled else { return }
        performScrollToBottom(using: proxy, animated: scrollToBottomRequest.animated)
      }
      .task(id: findScrollTarget) {
        guard let target = findScrollTarget else { return }
        await Task.yield()
        guard !Task.isCancelled else { return }
        scrollCoordinator.followsLatest = false
        scrollCoordinator.isUserDraggingTimeline = false
        scrollCoordinator.isProgrammaticScroll = true
        scrollCoordinator.isAnimatedProgrammaticScroll = true

        if target.needsLayoutSettle {
          proxy.scrollTo(target.messageID, anchor: .center)
          do {
            try await Task.sleep(for: .milliseconds(90))
          } catch {
            return
          }
          guard !Task.isCancelled else { return }
          if !scrollCoordinator.isUserDraggingTimeline {
            withAnimation(.easeInOut(duration: 0.2)) {
              proxy.scrollTo(target.messageID, anchor: .center)
            }
          }
          do {
            try await Task.sleep(for: .milliseconds(210))
          } catch {
            return
          }
          guard !Task.isCancelled else { return }
          if !scrollCoordinator.isUserDraggingTimeline {
            withAnimation(.easeInOut(duration: 0.16)) {
              proxy.scrollTo(target.messageID, anchor: .center)
            }
          }
          do {
            try await Task.sleep(for: .milliseconds(180))
          } catch {
            return
          }
        } else {
          withAnimation(.easeInOut(duration: 0.22)) {
            proxy.scrollTo(target.messageID, anchor: .center)
          }
          do {
            try await Task.sleep(for: .milliseconds(90))
          } catch {
            return
          }
          guard !Task.isCancelled else { return }
          if !scrollCoordinator.isUserDraggingTimeline {
            withAnimation(.easeInOut(duration: 0.16)) {
              proxy.scrollTo(target.messageID, anchor: .center)
            }
          }
          do {
            try await Task.sleep(for: .milliseconds(180))
          } catch {
            return
          }
        }

        guard !Task.isCancelled else { return }
        scrollCoordinator.isProgrammaticScroll = false
        scrollCoordinator.isAnimatedProgrammaticScroll = false
      }
      .onChange(of: chats.isGenerating(conversationID)) { _, generating in
        if generating {
          scrollCoordinator.followsLatest = true
          if showJumpToLatest { showJumpToLatest = false }
        } else if !scrollCoordinator.isNearBottom {
          if !showJumpToLatest { showJumpToLatest = true }
        }
      }
      .task(id: conversationID) {
        hasCompletedInitialScroll = false
        visibleMessageLimit = ChatMessageWindowPolicy.initialVisibleCount
        dismissedBottomBannerIDs = []
        isSearchingInChat = false
        inChatFindQuery = ""
        activeFindMatchIndex = 0
        isShowingFindSnippets = true
        findScrollTarget = nil
        isLoadingEarlierMessages = false
        pendingEarlierAnchorID = nil
        scrollCoordinator.reset(followsLatest: initialScrollMessageID == nil)
        showJumpToLatest = false

        scrollCoordinator.isProgrammaticScroll = true
        await Task.yield()
        guard !Task.isCancelled else {
          scrollCoordinator.isProgrammaticScroll = false
          return
        }

        if initialScrollMessageID == nil {
          if !scrollCoordinator.isUserDraggingTimeline {
            proxy.scrollTo(Self.bottomAnchorID, anchor: .bottom)
          }
          var previousContentHeight = scrollCoordinator.latestGeometry?.contentHeight ?? 0
          // Give List + MarkdownUI up to a few brief layout frames to
          // measure tall self-sizing bottom rows, stopping early once pinned.
          for _ in 0..<3 {
            do {
              try await Task.sleep(for: .milliseconds(32))
            } catch {
              scrollCoordinator.isProgrammaticScroll = false
              return
            }
            guard !Task.isCancelled else {
              scrollCoordinator.isProgrammaticScroll = false
              return
            }
            if scrollCoordinator.isUserDraggingTimeline { break }
            let geometry = scrollCoordinator.latestGeometry
            let shouldContinue = ChatTimelineGeometry.shouldContinueBottomSettle(
              geometry: geometry,
              previousContentHeight: previousContentHeight,
              isNearBottom: scrollCoordinator.isNearBottom
            )
            previousContentHeight = geometry?.contentHeight ?? previousContentHeight
            if shouldContinue {
              proxy.scrollTo(Self.bottomAnchorID, anchor: .bottom)
            } else {
              break
            }
          }
          await Task.yield()
          scrollCoordinator.isProgrammaticScroll = false
          withAnimation(.easeOut(duration: 0.14)) {
            hasCompletedInitialScroll = true
          }
          return
        }

        if !scrollCoordinator.isUserDraggingTimeline {
          scrollToInitialTarget(proxy)
        }

        do {
          try await Task.sleep(for: .milliseconds(32))
        } catch {
          scrollCoordinator.isProgrammaticScroll = false
          return
        }
        guard !Task.isCancelled else {
          scrollCoordinator.isProgrammaticScroll = false
          return
        }
        if !scrollCoordinator.isUserDraggingTimeline {
          scrollToInitialTarget(proxy)
        }
        await Task.yield()
        scrollCoordinator.isProgrammaticScroll = false
        withAnimation(.easeOut(duration: 0.14)) {
          hasCompletedInitialScroll = true
        }
        showJumpToLatest = !scrollCoordinator.isNearBottom
      }
    }
  }

  private func loadEarlierMessagesButton(
    hiddenCount: Int,
    allMessages: [ChatMessage],
    currentStartIndex: Int,
    anchorMessageID: ChatMessageID?
  ) -> some View {
    let batchCount = min(hiddenCount, ChatMessageWindowPolicy.loadMoreBatchSize)
    return HStack {
      Spacer()
      Button {
        guard !isLoadingEarlierMessages else { return }
        isLoadingEarlierMessages = true
        let targetConversationID = conversationID
        let batchStart = max(0, currentStartIndex - batchCount)
        let nextBatch = Array(allMessages[batchStart..<currentStartIndex])
        let expandedCount = (allMessages.count - currentStartIndex) + batchCount
        Task { @MainActor in
          await Task.detached(priority: .userInitiated) {
            MarkdownParseCache.shared.prewarm(messages: nextBatch)
          }.value
          guard conversationID == targetConversationID else { return }
          pendingEarlierAnchorID = anchorMessageID
          visibleMessageLimit = max(visibleMessageLimit, expandedCount)
          isLoadingEarlierMessages = false
        }
      } label: {
        HStack(spacing: 8) {
          if isLoadingEarlierMessages {
            ProgressView()
              .controlSize(.mini)
          } else {
            Image(systemName: "arrow.up.circle")
              .font(.system(size: 13, weight: .semibold))
          }
          Text(
            hiddenCount > batchCount
              ? "Load \(batchCount) earlier messages (\(hiddenCount) hidden)"
              : "Load \(hiddenCount) earlier message\(hiddenCount == 1 ? "" : "s")"
          )
          .font(.system(size: 13, weight: .medium))
        }
        .foregroundStyle(theme.secondaryForegroundColor)
        .padding(.horizontal, 14)
        .padding(.vertical, 8)
        .background(theme.surfaceColor, in: Capsule())
        .overlay(Capsule().stroke(theme.borderColor, lineWidth: 0.75))
      }
      .buttonStyle(.plain)
      .disabled(isLoadingEarlierMessages)
      Spacer()
    }
  }

  private func scrollToInitialTarget(_ proxy: ScrollViewProxy) {
    guard let initialScrollMessageID else { return }
    proxy.scrollTo(initialScrollMessageID, anchor: .center)
  }

  private func send() {
    let text = draft
    let attachments = pendingAttachments
    scrollCoordinator.followsLatest = true
    showJumpToLatest = false
    chats.send(
      conversationID: conversationID,
      text: text,
      attachments: attachments,
      onMessagePersisted: { committed in
        guard committed else { return } // Retry keeps text and attachment bytes.
        if draft == text { draft = "" }
        let sentIDs = Set(attachments.map(\.id))
        pendingAttachments.removeAll { sentIDs.contains($0.id) }
      }
    )
    scrollToBottom(animated: !scrollCoordinator.isNearBottom)
  }

  private func regenerate() {
    guard let currentConversation = conversation,
      configurationIssue(currentConversation) == nil,
      chats.canSend(conversationID)
    else { return }
    scrollCoordinator.followsLatest = true
    showJumpToLatest = false
    if chats.latestAssistantRequiresRegenerationConfirmation(conversationID) {
      showRegenerateConfirmation = true
    } else {
      chats.regenerate(conversationID: conversationID)
      scrollToBottom(animated: !scrollCoordinator.isNearBottom)
    }
  }

  private func targetLabel(_ conversation: ChatConversation) -> String {
    if StarterPreviewTarget.isStarterConversation(conversation) {
      let badge = appModel?.starterPreview.badgeText ?? "Free"
      return "\(StarterPreviewTarget.providerDisplayName) · \(StarterPreviewTarget.modelDisplayName) · \(badge)"
    }
    let accountName = providers.accounts.first(where: { $0.id == conversation.accountID })?.label
      ?? conversation.providerID.rawValue
    let modelName = providers.models(for: conversation.accountID, includeHidden: true)
      .first(where: { $0.model.id == conversation.modelID })?.model.displayName
      ?? conversation.modelID.rawValue
    return "\(accountName) · \(modelName)"
  }

  /// Remote failures name the connection that rejected the request: provider
  /// and model, with the account label only when one provider has several
  /// accounts and the label is the only way to tell them apart. Local failures
  /// never reached an account, so they get no context line at all.
  private func failureContextLabel(
    for message: ChatMessage,
    accountsByID: [ProviderAccountID: ProviderAccount]
  ) -> String? {
    guard message.status == .failed, message.failureOrigin == .remote else { return nil }
    guard let accountID = message.accountID,
      let account = accountsByID[accountID]
    else { return nil }

    var parts: [String] = []
    if providers.accounts.filter({ $0.providerID == account.providerID }).count > 1 {
      parts.append(account.label)
    }
    parts.append(
      providers.provider(for: account.providerID)?.displayName ?? account.providerID.rawValue
    )

    if let modelID = message.modelID {
      let modelName = providers.models(for: account.id, includeHidden: true)
        .first(where: { $0.model.id == modelID })?.model.displayName
      parts.append(modelName ?? modelID.rawValue)
    }
    return parts.joined(separator: " · ")
  }

  func configurationIssue(_ conversation: ChatConversation) -> String? {
    if let issue = chats.pendingConfigurationIssue(conversation.id) { return issue }
    if StarterPreviewTarget.isStarterConversation(conversation) {
      return nil
    }
    guard providers.definitions.contains(where: { $0.id == conversation.providerID }) else {
      return "This conversation references a provider that is no longer configured."
    }
    guard let account = providers.accounts.first(where: { $0.id == conversation.accountID }) else {
      return "The provider account used by this conversation was deleted. Select another account to continue."
    }
    guard account.isEnabled else {
      return "The selected provider account is disabled."
    }
    guard
      providers.credentialAccountIDs.contains(account.id)
        || !(providers.provider(for: account.providerID)?.requiresCredential ?? account.definition.requiresCredential)
    else {
      return "The selected account is missing its credential."
    }
    guard
      let model = providers.models(for: account.id, includeHidden: true).first(where: {
        $0.model.id == conversation.modelID
      })
    else {
      return "The selected model is missing. Choose another model to continue."
    }
    guard model.isAvailable else {
      return "The selected model is no longer reported by the provider."
    }
    return nil
  }

  /// Prioritized list of subtle, dismissible footer notices attached below the last message.
  /// Hidden while streaming and re-evaluated once streaming finishes.
  func conversationBottomBanners(
    for conversation: ChatConversation,
    isGenerating: Bool,
    latestDisplayedMessage: ChatMessage?
  ) -> [ChatConversationBanner] {
    guard !isGenerating else { return [] }

    var banners: [ChatConversationBanner] = []

    func appendIfNotDismissed(
      id: String,
      title: String,
      description: String,
      actions: [ChatConversationBanner.Action]
    ) {
      guard !dismissedBottomBannerIDs.contains(id) else { return }
      banners.append(
        ChatConversationBanner(
          id: id,
          title: title,
          description: description,
          actions: actions.map { action in
            ChatConversationBanner.Action(id: action.id, title: action.title) {
              dismissKeyboard()
              action.handler()
            }
          },
          onDismiss: {
            dismissedBottomBannerIDs.insert(id)
          }
        )
      )
    }

    if let configNotice = configurationIssueBannerSpec(for: conversation) {
      appendIfNotDismissed(
        id: configNotice.id,
        title: configNotice.title,
        description: configNotice.description,
        actions: configNotice.actions
      )
    }

    if StarterPreviewTarget.isStarterConversation(conversation),
      providers.accounts.isEmpty
    {
      let isStarterQuotaExhausted =
        appModel?.starterPreview.canSend == false
        || (latestDisplayedMessage.map { StarterPreviewTarget.isStarterQuotaExhausted($0) } ?? false)
      let isStarterFailure =
        latestDisplayedMessage.map { StarterPreviewTarget.isStarterFailure($0) } ?? false

      if isStarterQuotaExhausted {
        appendIfNotDismissed(
          id: "starter.exhausted",
          title: "Free preview ended",
          description: "Connect your own provider API key to continue this conversation.",
          actions: [
            ChatConversationBanner.Action(title: "Connect provider") {
              BYOKAppAnalytics.track(.connectProviderOpened, dimension: .starterExhausted)
              showConnections = true
            }
          ]
        )
      } else if isStarterFailure {
        appendIfNotDismissed(
          id: "starter.failed",
          title: "Connect your own provider",
          description: "The free preview couldn't complete this request. Connect your own provider API key to send requests directly.",
          actions: [
            ChatConversationBanner.Action(title: "Connect provider") {
              BYOKAppAnalytics.track(.connectProviderOpened, dimension: .starterExhausted)
              showConnections = true
            }
          ]
        )
      }
    }

    let omitted = conversation.lastContextOmittedMessageCount
    if omitted > 0, latestDisplayedMessage?.status != .failed {
      appendIfNotDismissed(
        id: "context.omitted.\(omitted)",
        title: "Context trimmed",
        description:
          "\(omitted) earlier \(omitted == 1 ? "message was" : "messages were") omitted from the latest request to fit the context window.",
        actions: [
          ChatConversationBanner.Action(title: "View usage") {
            showUsage = true
          }
        ]
      )
    }

    return banners
  }

  private func configurationIssueBannerSpec(
    for conversation: ChatConversation
  ) -> (id: String, title: String, description: String, actions: [ChatConversationBanner.Action])? {
    if chats.pendingConfigurationIssue(conversation.id) != nil {
      return (
        id: "config.pending",
        title: "Settings didn't save",
        description: "Chat settings couldn't be saved. Review your settings before sending.",
        actions: [
          ChatConversationBanner.Action(title: "Chat settings") {
            showChatSettings = true
          }
        ]
      )
    }

    if StarterPreviewTarget.isStarterConversation(conversation) {
      return nil
    }

    let hasEnabledAccount = providers.accounts.contains(where: \.isEnabled)

    guard providers.definitions.contains(where: { $0.id == conversation.providerID }) else {
      return (
        id: "config.provider_missing.\(conversation.providerID.rawValue)",
        title: "Provider unavailable",
        description: "This chat references a provider that is no longer configured. Choose another model to continue.",
        actions: [
          hasEnabledAccount
            ? ChatConversationBanner.Action(title: "Switch model") { showTargetSettings = true }
            : ChatConversationBanner.Action(title: "Connect provider") { showConnections = true }
        ]
      )
    }

    guard let account = providers.accounts.first(where: { $0.id == conversation.accountID }) else {
      return (
        id: "config.account_deleted.\(conversation.accountID.rawValue)",
        title: "Connection removed",
        description: "The provider account used by this chat was deleted. Choose another connection to continue.",
        actions: [
          hasEnabledAccount
            ? ChatConversationBanner.Action(title: "Switch model") { showTargetSettings = true }
            : ChatConversationBanner.Action(title: "Connect provider") { showConnections = true }
        ]
      )
    }

    guard account.isEnabled else {
      return (
        id: "config.account_disabled.\(account.id.rawValue)",
        title: "Connection disabled",
        description: "\"\(account.label)\" is turned off. Switch models or re-enable it in Connections.",
        actions: [
          ChatConversationBanner.Action(title: "Switch model") { showTargetSettings = true },
          ChatConversationBanner.Action(title: "Connections") { showConnections = true },
        ]
      )
    }

    guard
      providers.credentialAccountIDs.contains(account.id)
        || !(providers.provider(for: account.providerID)?.requiresCredential ?? account.definition.requiresCredential)
    else {
      return (
        id: "config.missing_credential.\(account.id.rawValue)",
        title: "API key required",
        description: "\"\(account.label)\" is missing its API key. Add a key or switch models to continue.",
        actions: [
          ChatConversationBanner.Action(title: "Add API key") { showConnections = true },
          ChatConversationBanner.Action(title: "Switch model") { showTargetSettings = true },
        ]
      )
    }

    guard
      let model = providers.models(for: account.id, includeHidden: true).first(where: {
        $0.model.id == conversation.modelID
      })
    else {
      return (
        id: "config.model_missing.\(conversation.modelID.rawValue)",
        title: "Model unavailable",
        description: "The model used in this chat was removed. Choose another model to continue.",
        actions: [
          ChatConversationBanner.Action(title: "Switch model") { showTargetSettings = true }
        ]
      )
    }

    guard model.isAvailable else {
      return (
        id: "config.model_unavailable.\(conversation.modelID.rawValue)",
        title: "Model unavailable",
        description: "The model used in this chat is no longer available. Choose another model to continue.",
        actions: [
          ChatConversationBanner.Action(title: "Switch model") { showTargetSettings = true }
        ]
      )
    }

    return nil
  }

  func openInChatFind() {
    isSearchingInChat = true
    isShowingFindSnippets = true
    inChatFindFocusToken &+= 1
  }

  func closeInChatFind() {
    dismissKeyboard()
    isSearchingInChat = false
    inChatFindQuery = ""
    activeFindMatchIndex = 0
    isShowingFindSnippets = true
    findScrollTarget = nil
  }

  private func selectInChatFindMatch(
    at index: Int,
    in findIndex: ChatInChatFindIndex,
    messages: [ChatMessage]
  ) {
    guard findIndex.matches.indices.contains(index) else { return }
    let match = findIndex.matches[index]
    activeFindMatchIndex = index
    isShowingFindSnippets = false
    dismissKeyboard()
    _ = ensureMessageVisible(match.messageID, in: messages)
    findScrollTarget = ChatInChatFindScrollTarget(
      messageID: match.messageID,
      needsLayoutSettle: true
    )
  }

  private func advanceInChatFind(
    delta: Int,
    in findIndex: ChatInChatFindIndex,
    messages: [ChatMessage]
  ) {
    guard !findIndex.matches.isEmpty else { return }
    guard
      let next = ChatInChatFindSupport.nextMatchIndex(
        current: activeFindMatchIndex,
        delta: delta,
        count: findIndex.matches.count
      )
    else { return }
    let match = findIndex.matches[next]
    let wasShowingSnippets = isShowingFindSnippets
    activeFindMatchIndex = next
    if wasShowingSnippets {
      isShowingFindSnippets = false
      dismissKeyboard()
    }
    let didExpandWindow = ensureMessageVisible(match.messageID, in: messages)
    findScrollTarget = ChatInChatFindScrollTarget(
      messageID: match.messageID,
      needsLayoutSettle: wasShowingSnippets || didExpandWindow
    )
  }

  @discardableResult
  private func ensureMessageVisible(_ messageID: ChatMessageID, in messages: [ChatMessage]) -> Bool {
    guard let index = messages.firstIndex(where: { $0.id == messageID }) else { return false }
    let needed = messages.count - max(0, index - ChatMessageWindowPolicy.searchContextAbove)
    if needed > visibleMessageLimit {
      visibleMessageLimit = needed
      return true
    }
    return false
  }

  func dismissKeyboard() {
    UIApplication.shared.sendAction(
      #selector(UIResponder.resignFirstResponder),
      to: nil,
      from: nil,
      for: nil
    )
  }

  func scrollToBottom(animated: Bool = true) {
    scrollToBottomRequest = ChatScrollToBottomRequest(
      id: scrollToBottomRequest.id &+ 1,
      animated: animated
    )
  }

  private func performScrollToBottom(using proxy: ScrollViewProxy, animated: Bool) {
    scrollCoordinator.programmaticScrollGeneration &+= 1
    let generation = scrollCoordinator.programmaticScrollGeneration
    scrollCoordinator.isProgrammaticScroll = true
    scrollCoordinator.isAnimatedProgrammaticScroll = animated
    if animated {
      withAnimation(.easeOut(duration: 0.22)) {
        proxy.scrollTo(Self.bottomAnchorID, anchor: .bottom)
      }
    } else {
      proxy.scrollTo(Self.bottomAnchorID, anchor: .bottom)
    }
    Task { @MainActor in
      try? await Task.sleep(for: animated ? .milliseconds(250) : .milliseconds(60))
      guard scrollCoordinator.programmaticScrollGeneration == generation else { return }
      // If tall variable-height cells expanded during a long animated jump,
      // finish with one silent un-animated snap to the true bottom.
      if animated, !scrollCoordinator.isUserDraggingTimeline, scrollCoordinator.followsLatest,
        scrollCoordinator.latestGeometry?.needsBottomPin ?? false
      {
        scrollCoordinator.isAnimatedProgrammaticScroll = false
        proxy.scrollTo(Self.bottomAnchorID, anchor: .bottom)
        try? await Task.sleep(for: .milliseconds(50))
        guard scrollCoordinator.programmaticScrollGeneration == generation else { return }
      }
      scrollCoordinator.isProgrammaticScroll = false
      scrollCoordinator.isAnimatedProgrammaticScroll = false
    }
  }
}

private struct MCPToolApprovalCard: View {
  let request: MCPToolApprovalRequest
  let resolve: (MCPToolApprovalDecision) -> Void

  @State private var isResolving = false
  @Environment(\.appFoundationTheme) private var theme

  private var isDestructive: Bool {
    request.destructiveHint == true
  }

  var body: some View {
    VStack(alignment: .leading, spacing: 12) {
      HStack(alignment: .top, spacing: 10) {
        Image(systemName: isDestructive ? "exclamationmark.shield.fill" : "hand.raised.fill")
          .font(.system(size: 15, weight: .semibold))
          .foregroundStyle(isDestructive ? Color.orange : theme.accentColor)
          .frame(width: 34, height: 34)
          .background(
            (isDestructive ? Color.orange : theme.accentColor).opacity(0.14),
            in: RoundedRectangle(cornerRadius: 10, style: .continuous)
          )
          .accessibilityHidden(true)

        VStack(alignment: .leading, spacing: 3) {
          Text("Allow tool call?")
            .font(.system(size: 15, weight: .semibold))
            .foregroundStyle(theme.primaryForegroundColor)
          Text("\(request.serverName) · \(request.displayName)")
            .font(.system(size: 13, weight: .medium))
            .foregroundStyle(theme.primaryForegroundColor)
          Text(request.toolDescription)
            .font(.system(size: 12))
            .foregroundStyle(theme.secondaryForegroundColor)
            .fixedSize(horizontal: false, vertical: true)
        }
      }

      if request.readOnlyHint == true || isDestructive {
        HStack(spacing: 7) {
          if request.readOnlyHint == true {
            Label("Read-only", systemImage: "eye")
              .font(.system(size: 11, weight: .semibold))
              .foregroundStyle(theme.secondaryForegroundColor)
              .padding(.horizontal, 8)
              .padding(.vertical, 4)
              .background(theme.elevatedSurfaceColor, in: Capsule())
              .overlay(Capsule().stroke(theme.borderColor, lineWidth: 0.6))
          }
          if isDestructive {
            HStack(spacing: 4) {
              Image(systemName: "exclamationmark.triangle.fill")
                .foregroundStyle(Color.orange)
              Text("Destructive")
                .foregroundStyle(theme.primaryForegroundColor)
            }
            .font(.system(size: 11, weight: .semibold))
            .padding(.horizontal, 8)
            .padding(.vertical, 4)
            .background(Color.orange.opacity(0.14), in: Capsule())
            .overlay(Capsule().stroke(Color.orange.opacity(0.38), lineWidth: 0.6))
          }
        }
      }

      DisclosureGroup("Arguments") {
        MCPPayloadBlock(
          text: request.arguments.prettyJSONString()
        )
        .padding(.top, 6)
      }
      .font(.system(size: 12, weight: .semibold))
      .foregroundStyle(theme.primaryForegroundColor)
      .tint(theme.accentColor)

      if isResolving {
        HStack(spacing: 8) {
          ProgressView().controlSize(.small)
          Text("Applying decision…")
            .font(.system(size: 12, weight: .medium))
            .foregroundStyle(theme.secondaryForegroundColor)
        }
        .padding(.top, 2)
      } else {
        ViewThatFits(in: .horizontal) {
          HStack(spacing: 8) {
            denyButton
            Spacer(minLength: 4)
            allowOnceButton
            alwaysAllowButton
          }
          VStack(spacing: 8) {
            HStack(spacing: 8) {
              denyButton
              allowOnceButton
            }
            .frame(maxWidth: .infinity, alignment: .trailing)
            alwaysAllowButton.frame(maxWidth: .infinity, alignment: .trailing)
          }
        }
        .font(.system(size: 13, weight: .semibold))
      }
    }
    .padding(14)
    .background(theme.surfaceColor, in: RoundedRectangle(cornerRadius: 18, style: .continuous))
    .overlay(
      RoundedRectangle(cornerRadius: 18, style: .continuous)
        .stroke(
          isDestructive ? Color.orange.opacity(0.45) : theme.borderColor,
          lineWidth: 0.85
        )
    )
  }

  private func submit(_ decision: MCPToolApprovalDecision) {
    guard !isResolving else { return }
    isResolving = true
    resolve(decision)
  }

  private var denyButton: some View {
    Button("Deny", role: .destructive) { submit(.deny) }
      .buttonStyle(.bordered)
  }

  @ViewBuilder
  private var allowOnceButton: some View {
    if isDestructive {
      Button("Allow Once") { submit(.allowOnce) }
        .buttonStyle(.borderedProminent)
        .tint(Color.orange)
    } else {
      Button("Allow Once") { submit(.allowOnce) }
        .buttonStyle(.bordered)
        .tint(theme.accentColor)
    }
  }

  @ViewBuilder
  private var alwaysAllowButton: some View {
    if isDestructive {
      Button("Always Allow") { submit(.alwaysAllow) }
        .buttonStyle(.bordered)
        .tint(theme.secondaryForegroundColor)
    } else {
      Button("Always Allow") { submit(.alwaysAllow) }
        .buttonStyle(.borderedProminent)
        .tint(theme.accentColor)
    }
  }
}

nonisolated enum MCPToolCallPresentation {
  static let inlinePreviewLineLimit = 14
  static let inlinePreviewCharacterLimit = 1_400

  private static let preferredSummaryKeys: [String] = [
    "path",
    "url",
    "uri",
    "endpoint",
    "query",
    "q",
    "file",
    "file_path",
    "filePath",
    "command",
    "symbol",
    "search",
    "pattern",
    "name",
    "title",
    "topic",
    "id",
    "sql",
    "expression",
    "prompt",
    "message",
    "text",
  ]

  struct PayloadPreview: Equatable, Sendable {
    let displayedText: String
    let isTruncated: Bool
    let lineCount: Int
    let toggleLabel: String
  }

  static func hasArguments(_ arguments: JSONValue) -> Bool {
    switch arguments {
    case .null:
      return false
    case .string(let value):
      return !value.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    case .array(let values):
      return !values.isEmpty
    case .object(let values):
      return !values.isEmpty
    case .number, .bool:
      return true
    }
  }

  static func argumentSummary(for arguments: JSONValue, maxLength: Int = 44) -> String? {
    switch arguments {
    case .null:
      return nil

    case .string(let value):
      return normalizedSnippet(value, maxLength: maxLength)

    case .number, .bool:
      return scalarSummary(arguments).flatMap { normalizedSnippet($0, maxLength: maxLength) }

    case .array(let values):
      guard !values.isEmpty else { return nil }
      return "\(values.count) \(values.count == 1 ? "item" : "items")"

    case .object(let map):
      guard !map.isEmpty else { return nil }

      for key in preferredSummaryKeys {
        if case .string(let value)? = map[key],
          let snippet = normalizedSnippet(value, maxLength: maxLength)
        {
          return snippet
        }
      }

      if map.count == 1, let (key, value) = map.first {
        switch value {
        case .string(let text):
          return normalizedSnippet(text, maxLength: maxLength)
        case .number, .bool:
          if let scalar = scalarSummary(value) {
            return normalizedSnippet("\(key): \(scalar)", maxLength: maxLength)
          }
          return nil
        case .array(let items):
          return normalizedSnippet(
            "\(key): \(items.count) \(items.count == 1 ? "item" : "items")",
            maxLength: maxLength
          )
        case .object(let nested):
          return normalizedSnippet(
            "\(key): \(nested.count) \(nested.count == 1 ? "field" : "fields")",
            maxLength: maxLength
          )
        case .null:
          return nil
        }
      }

      let sortedKeys = map.keys.sorted()
      for key in sortedKeys {
        if case .string(let value)? = map[key],
          let snippet = normalizedSnippet(value, maxLength: maxLength)
        {
          return snippet
        }
      }

      let scalarPairs = sortedKeys.compactMap { key -> String? in
        guard let value = map[key], let scalar = scalarSummary(value) else { return nil }
        return "\(key): \(scalar)"
      }
      if !scalarPairs.isEmpty {
        return normalizedSnippet(scalarPairs.prefix(2).joined(separator: ", "), maxLength: maxLength)
      }

      return "\(map.count) args"
    }
  }

  static func payloadPreview(for text: String, isExpanded: Bool) -> PayloadPreview {
    let lines = text.split(separator: "\n", omittingEmptySubsequences: false)
    let exceedsLines = lines.count > inlinePreviewLineLimit
    let exceedsChars = text.count > inlinePreviewCharacterLimit
    let isLong = exceedsLines || exceedsChars

    let displayedText: String
    if isLong, !isExpanded {
      let lineCapped = exceedsLines
        ? lines.prefix(inlinePreviewLineLimit).joined(separator: "\n")
        : text
      let charCapped = lineCapped.count > inlinePreviewCharacterLimit
        ? String(lineCapped.prefix(inlinePreviewCharacterLimit))
        : lineCapped
      displayedText = charCapped + "\n…"
    } else {
      displayedText = text
    }

    let toggleLabel: String
    if isExpanded {
      toggleLabel = "Show less"
    } else if exceedsLines {
      toggleLabel = "Show all \(lines.count) lines"
    } else {
      toggleLabel = "Show all"
    }

    return PayloadPreview(
      displayedText: displayedText,
      isTruncated: isLong,
      lineCount: lines.count,
      toggleLabel: toggleLabel
    )
  }

  static func byteSizeLabel(for text: String) -> String {
    ByteCountFormatter.string(fromByteCount: Int64(text.utf8.count), countStyle: .file)
  }

  private static func scalarSummary(_ value: JSONValue) -> String? {
    switch value {
    case .string(let text):
      let collapsed = collapseWhitespace(text)
      return collapsed.isEmpty ? nil : collapsed
    case .number(let number):
      if let exact = Int(exactly: number) {
        return String(exact)
      }
      return number.isFinite ? String(number) : nil
    case .bool(let flag):
      return flag ? "true" : "false"
    case .object, .array, .null:
      return nil
    }
  }

  private static func collapseWhitespace(_ raw: String) -> String {
    raw
      .components(separatedBy: .whitespacesAndNewlines)
      .filter { !$0.isEmpty }
      .joined(separator: " ")
  }

  private static func normalizedSnippet(_ raw: String, maxLength: Int) -> String? {
    let collapsed = collapseWhitespace(raw)
    guard !collapsed.isEmpty else { return nil }
    guard maxLength > 0 else { return nil }
    guard collapsed.count > maxLength else { return collapsed }
    let limit = max(1, maxLength - 1)
    let prefix = String(collapsed.prefix(limit)).trimmingCharacters(in: .whitespaces)
    return "\(prefix)…"
  }
}

private struct MCPToolRunningCard: View {
  let call: ChatToolCall
  let displayName: String
  let isWaitingForApproval: Bool

  @Environment(\.appFoundationTheme) private var theme
  @State private var expanded = false
  @State private var showingInspector = false

  private var argumentSummary: String? {
    MCPToolCallPresentation.argumentSummary(for: call.arguments)
  }

  private var hasArguments: Bool {
    MCPToolCallPresentation.hasArguments(call.arguments)
  }

  var body: some View {
    VStack(alignment: .leading, spacing: 0) {
      HStack(spacing: 4) {
        Button {
          withAnimation(.snappy(duration: 0.2)) {
            expanded.toggle()
          }
        } label: {
          HStack(spacing: 6) {
            ProgressView()
              .controlSize(.mini)
              .frame(width: 14, height: 14)

            Text(displayName)
              .font(.system(size: 13, weight: .semibold))
              .foregroundStyle(expanded ? theme.primaryForegroundColor : theme.secondaryForegroundColor)
              .lineLimit(1)
              .layoutPriority(1)

            if let argumentSummary {
              Text(argumentSummary)
                .font(.system(size: 12.5))
                .foregroundStyle(theme.secondaryForegroundColor.opacity(0.85))
                .lineLimit(1)
                .truncationMode(.middle)
            }

            Text(isWaitingForApproval ? "· Waiting for approval" : "· Running…")
              .font(.system(size: 12.5, weight: .medium))
              .foregroundStyle(isWaitingForApproval ? Color.orange : theme.secondaryForegroundColor)
              .lineLimit(1)
              .layoutPriority(1)

            Image(systemName: "chevron.right")
              .font(.system(size: 10.5, weight: .semibold))
              .foregroundStyle(expanded ? theme.primaryForegroundColor : theme.secondaryForegroundColor)
              .rotationEffect(.degrees(expanded ? 90 : 0))
          }
          .padding(.vertical, 6)
          .frame(minHeight: 34)
          .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(
          "\(displayName), \(isWaitingForApproval ? "Waiting for approval" : "Running")"
        )
        .accessibilityValue(expanded ? "Expanded" : "Collapsed")

        if expanded, hasArguments {
          Button {
            showingInspector = true
          } label: {
            Image(systemName: "arrow.up.left.and.arrow.down.right")
              .font(.system(size: 11.5, weight: .semibold))
              .foregroundStyle(theme.secondaryForegroundColor)
              .frame(width: 32, height: 32)
              .contentShape(Rectangle())
          }
          .buttonStyle(.plain)
          .accessibilityLabel("Inspect full payload")
        }
      }

      if expanded {
        VStack(alignment: .leading, spacing: 8) {
          if hasArguments {
            MCPPayloadBlock(
              title: "ARGUMENTS",
              text: call.arguments.prettyJSONString(),
              onInspect: { showingInspector = true }
            )
          } else {
            Text("No arguments")
              .font(.caption)
              .foregroundStyle(theme.secondaryForegroundColor)
          }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.leading, 12)
        .padding(.vertical, 2)
        .overlay(alignment: .leading) {
          RoundedRectangle(cornerRadius: 1.5, style: .continuous)
            .fill(isWaitingForApproval ? Color.orange.opacity(0.45) : theme.borderColor)
            .frame(width: 2)
            .padding(.vertical, 2)
            .accessibilityHidden(true)
        }
        .padding(.top, 4)
      }
    }
    .sheet(isPresented: $showingInspector) {
      MCPToolCallInspectorSheet(
        call: call,
        result: nil,
        displayName: displayName,
        state: isWaitingForApproval ? .waitingForApproval : .running,
        roundNote: ""
      )
    }
  }
}

struct MCPToolResultRow: View {
  let call: ChatToolCall
  let result: ChatToolResult?
  let displayName: String
  var roundNote: String = ""

  @Environment(\.appFoundationTheme) private var theme
  @State private var expanded = false
  @State private var showingInspector = false

  private var failed: Bool { result?.isError == true || result == nil }

  private var argumentSummary: String? {
    MCPToolCallPresentation.argumentSummary(for: call.arguments)
  }

  private var hasArguments: Bool {
    MCPToolCallPresentation.hasArguments(call.arguments)
  }

  var body: some View {
    VStack(alignment: .leading, spacing: 0) {
      HStack(spacing: 4) {
        Button {
          withAnimation(.snappy(duration: 0.2)) {
            expanded.toggle()
          }
        } label: {
          HStack(spacing: 6) {
            Image(systemName: "wrench.and.screwdriver")
              .font(.system(size: 11.5, weight: .semibold))
              .foregroundStyle(
                failed
                  ? Color.orange
                  : (expanded ? theme.primaryForegroundColor : theme.secondaryForegroundColor)
              )
              .frame(width: 14, height: 14)

            Text(displayName)
              .font(.system(size: 13, weight: .semibold))
              .foregroundStyle(expanded ? theme.primaryForegroundColor : theme.secondaryForegroundColor)
              .lineLimit(1)
              .layoutPriority(1)

            if let argumentSummary {
              Text(argumentSummary)
                .font(.system(size: 12.5))
                .foregroundStyle(theme.secondaryForegroundColor.opacity(0.85))
                .lineLimit(1)
                .truncationMode(.middle)
            }

            if failed {
              HStack(spacing: 3) {
                Image(systemName: "exclamationmark.triangle")
                  .font(.system(size: 11, weight: .semibold))
                  .accessibilityHidden(true)
                Text("Failed")
                  .font(.system(size: 12.5, weight: .medium))
                  .lineLimit(1)
              }
              .foregroundStyle(Color.orange)
              .layoutPriority(1)
            }

            Image(systemName: "chevron.right")
              .font(.system(size: 10.5, weight: .semibold))
              .foregroundStyle(expanded ? theme.primaryForegroundColor : theme.secondaryForegroundColor)
              .rotationEffect(.degrees(expanded ? 90 : 0))
          }
          .padding(.vertical, 5)
          .frame(minHeight: 32)
          .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(failed ? "\(displayName), Failed" : "\(displayName), Done")
        .accessibilityValue(expanded ? "Expanded" : "Collapsed")

        if expanded {
          Button {
            showingInspector = true
          } label: {
            Image(systemName: "arrow.up.left.and.arrow.down.right")
              .font(.system(size: 11.5, weight: .semibold))
              .foregroundStyle(theme.secondaryForegroundColor)
              .frame(width: 32, height: 32)
              .contentShape(Rectangle())
          }
          .buttonStyle(.plain)
          .accessibilityLabel("Inspect full payload")
        }
      }

      if expanded {
        VStack(alignment: .leading, spacing: 8) {
          if hasArguments {
            MCPPayloadBlock(
              title: "ARGUMENTS",
              text: call.arguments.prettyJSONString(),
              onInspect: { showingInspector = true }
            )
          } else {
            Text("No arguments")
              .font(.caption)
              .foregroundStyle(theme.secondaryForegroundColor)
          }

          if let result {
            MCPPayloadBlock(
              title: result.isError ? "ERROR" : "RESULT",
              dotColor: result.isError ? Color.orange : Color.green.opacity(0.85),
              isError: result.isError,
              text: result.content.prettyJSONString(),
              onInspect: { showingInspector = true }
            )
          } else {
            Text("No tool result was persisted. The tool round was interrupted or failed before completion.")
              .font(.caption)
              .foregroundStyle(Color.orange)
          }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.leading, 12)
        .padding(.vertical, 2)
        .overlay(alignment: .leading) {
          RoundedRectangle(cornerRadius: 1.5, style: .continuous)
            .fill(failed ? Color.orange.opacity(0.45) : theme.borderColor)
            .frame(width: 2)
            .padding(.vertical, 2)
            .accessibilityHidden(true)
        }
        .padding(.top, 4)
      }
    }
    .sheet(isPresented: $showingInspector) {
      MCPToolCallInspectorSheet(
        call: call,
        result: result,
        displayName: displayName,
        state: failed ? .failed : .completed,
        roundNote: roundNote
      )
    }
  }
}

struct MCPPayloadBlock: View {
  let title: String?
  let dotColor: Color?
  let isError: Bool
  let text: String
  let allowsCollapse: Bool
  let onInspect: (() -> Void)?

  @Environment(\.appFoundationTheme) private var theme
  @Environment(\.colorScheme) private var colorScheme
  @State private var isExpanded = false

  init(
    title: String? = nil,
    dotColor: Color? = nil,
    isError: Bool = false,
    text: String,
    allowsCollapse: Bool = true,
    onInspect: (() -> Void)? = nil
  ) {
    self.title = title
    self.dotColor = dotColor
    self.isError = isError
    self.text = text
    self.allowsCollapse = allowsCollapse
    self.onInspect = onInspect
  }

  private var resolvedDotColor: Color {
    dotColor ?? (isError ? Color.orange : theme.accentColor)
  }

  var body: some View {
    let preview = allowsCollapse
      ? MCPToolCallPresentation.payloadPreview(for: text, isExpanded: isExpanded)
      : MCPToolCallPresentation.PayloadPreview(
        displayedText: text,
        isTruncated: false,
        lineCount: text.split(separator: "\n", omittingEmptySubsequences: false).count,
        toggleLabel: ""
      )
    let highlighted = MCPJSONSyntaxHighlighter.highlight(
      preview.displayedText,
      isDark: colorScheme == .dark,
      accentColor: theme.accentColor,
      textColor: theme.primaryForegroundColor,
      mutedColor: theme.secondaryForegroundColor
    )

    VStack(spacing: 0) {
      if let title {
        HStack(spacing: 6) {
          Circle()
            .fill(resolvedDotColor)
            .frame(width: 6, height: 6)

          Text(title)
            .font(.system(size: 10.5, weight: .semibold, design: .monospaced))
            .foregroundStyle(isError ? Color.orange : theme.secondaryForegroundColor)

          Text(metadataLabel(lineCount: preview.lineCount))
            .font(.system(size: 10.5))
            .monospacedDigit()
            .foregroundStyle(theme.secondaryForegroundColor.opacity(0.8))
            .lineLimit(1)

          Spacer(minLength: 6)

          CopyButton(text: text, accessibilityTitle: "Copy payload", size: .compact)
        }
        .padding(.leading, 11)
        .padding(.trailing, 2)
        .frame(minHeight: 36)
        .background(theme.elevatedSurfaceColor)

        Rectangle()
          .fill(theme.borderColor)
          .frame(height: 0.5)
      }

      ZStack(alignment: .topTrailing) {
        ScrollView(.horizontal) {
          Text(highlighted)
            .font(.system(size: 12, design: .monospaced))
            .lineSpacing(2)
            .fixedSize(horizontal: true, vertical: true)
            .textSelection(.enabled)
            .padding(.horizontal, 12)
            .padding(.vertical, 10)
            .padding(.trailing, title == nil ? 36 : 0)
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .scrollIndicators(.visible)

        if title == nil {
          CopyButton(text: text, accessibilityTitle: "Copy payload", size: .compact)
            .padding(2)
        }
      }

      if allowsCollapse, preview.isTruncated {
        Rectangle()
          .fill(theme.borderColor)
          .frame(height: 0.5)

        HStack(spacing: 0) {
          Button {
            withAnimation(.snappy(duration: 0.2)) {
              isExpanded.toggle()
            }
          } label: {
            Label(
              preview.toggleLabel,
              systemImage: isExpanded ? "chevron.up" : "chevron.down"
            )
            .font(.system(size: 12, weight: .semibold))
            .foregroundStyle(theme.secondaryForegroundColor)
            .frame(maxWidth: .infinity)
            .frame(height: 36)
            .contentShape(Rectangle())
          }
          .buttonStyle(.plain)

          if let onInspect {
            Rectangle()
              .fill(theme.borderColor)
              .frame(width: 0.5, height: 36)

            Button {
              onInspect()
            } label: {
              Label("Inspect", systemImage: "arrow.up.left.and.arrow.down.right")
                .font(.system(size: 12, weight: .semibold))
                .foregroundStyle(theme.secondaryForegroundColor)
                .padding(.horizontal, 12)
                .frame(height: 36)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
          }
        }
      }
    }
    .background(theme.surfaceColor)
    .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
    .overlay(
      RoundedRectangle(cornerRadius: 12, style: .continuous)
        .stroke(isError ? Color.orange.opacity(0.38) : theme.borderColor, lineWidth: 0.75)
    )
  }

  private func metadataLabel(lineCount: Int) -> String {
    let size = MCPToolCallPresentation.byteSizeLabel(for: text)
    if lineCount > 1 {
      return "· \(size) · \(lineCount) lines"
    }
    return "· \(size)"
  }
}

private struct MCPToolCallInspectorSheet: View {
  enum StateKind {
    case running
    case waitingForApproval
    case completed
    case failed
  }

  let call: ChatToolCall
  let result: ChatToolResult?
  let displayName: String
  let state: StateKind
  let roundNote: String

  @Environment(\.dismiss) private var dismiss
  @Environment(\.appFoundationTheme) private var theme

  private var trimmedRoundNote: String {
    roundNote.trimmingCharacters(in: .whitespacesAndNewlines)
  }

  private var hasArguments: Bool {
    MCPToolCallPresentation.hasArguments(call.arguments)
  }

  private var statusPresentation: (label: String, symbol: String, tint: Color) {
    switch state {
    case .running:
      return ("Running", "clock", theme.secondaryForegroundColor)
    case .waitingForApproval:
      return ("Waiting for approval", "hand.raised", Color.orange)
    case .completed:
      return ("Done", "checkmark", Color.green)
    case .failed:
      return ("Failed", "xmark", Color.orange)
    }
  }

  private var metadataSubtitle: String {
    var parts: [String] = []
    if call.name != displayName {
      parts.append(call.name)
    }
    if !call.id.isEmpty {
      parts.append(call.id)
    }
    return parts.joined(separator: " · ")
  }

  var body: some View {
    let status = statusPresentation
    NavigationStack {
      ScrollView {
        VStack(alignment: .leading, spacing: 14) {
          VStack(alignment: .leading, spacing: 6) {
            HStack(spacing: 8) {
              Image(systemName: status.symbol)
                .font(.system(size: 12, weight: .semibold))
                .foregroundStyle(status.tint)

              Text(displayName)
                .font(.headline)
                .foregroundStyle(theme.primaryForegroundColor)

              Text(status.label)
                .font(.caption2.weight(.semibold))
                .foregroundStyle(status.tint)
                .padding(.horizontal, 7)
                .padding(.vertical, 3)
                .background(status.tint.opacity(0.14), in: Capsule())
            }

            if !metadataSubtitle.isEmpty {
              Text(metadataSubtitle)
                .font(.caption.monospaced())
                .foregroundStyle(theme.secondaryForegroundColor)
                .textSelection(.enabled)
            }
          }

          if !trimmedRoundNote.isEmpty {
            VStack(alignment: .leading, spacing: 6) {
              Text("Model Note")
                .font(.caption.weight(.semibold))
                .foregroundStyle(theme.secondaryForegroundColor)
              Text(trimmedRoundNote)
                .font(.callout)
                .foregroundStyle(theme.primaryForegroundColor)
                .textSelection(.enabled)
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(12)
                .background(
                  theme.surfaceColor,
                  in: RoundedRectangle(cornerRadius: 12, style: .continuous)
                )
                .overlay(
                  RoundedRectangle(cornerRadius: 12, style: .continuous)
                    .stroke(theme.borderColor, lineWidth: 0.75)
                )
            }
          }

          if hasArguments {
            MCPPayloadBlock(
              title: "ARGUMENTS",
              text: call.arguments.prettyJSONString(),
              allowsCollapse: false
            )
          } else {
            Text("No arguments were sent for this tool call.")
              .font(.caption)
              .foregroundStyle(theme.secondaryForegroundColor)
          }

          switch state {
          case .running, .waitingForApproval:
            EmptyView()
          case .completed, .failed:
            if let result {
              MCPPayloadBlock(
                title: result.isError ? "ERROR" : "RESULT",
                dotColor: result.isError ? Color.orange : Color.green.opacity(0.85),
                isError: result.isError,
                text: result.content.prettyJSONString(),
                allowsCollapse: false
              )
            } else {
              Text("No tool result was persisted. The tool round was interrupted or failed before completion.")
                .font(.caption)
                .foregroundStyle(Color.orange)
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(12)
                .background(
                  Color.orange.opacity(0.08),
                  in: RoundedRectangle(cornerRadius: 12, style: .continuous)
                )
                .overlay(
                  RoundedRectangle(cornerRadius: 12, style: .continuous)
                    .stroke(Color.orange.opacity(0.32), lineWidth: 0.75)
                )
            }
          }
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 14)
      }
      .background(theme.backgroundColor.ignoresSafeArea())
      .navigationTitle("Tool Details")
      .navigationBarTitleDisplayMode(.inline)
      .toolbar {
        ToolbarItem(placement: .cancellationAction) {
          Button("Close") { dismiss() }
        }
      }
    }
    .presentationDetents([.medium, .large])
    .presentationDragIndicator(.visible)
  }
}

enum MCPJSONSyntaxHighlighter {
  private static let tokenRegex = try? NSRegularExpression(
    pattern: #"("(?:\\.|[^"\\])*")(\s*:)?|\b(true|false|null)\b|-?\d+(?:\.\d+)?(?:[eE][+-]?\d+)?"#
  )

  static func highlight(
    _ source: String,
    isDark: Bool,
    accentColor: Color,
    textColor: Color,
    mutedColor: Color
  ) -> AttributedString {
    var attributed = AttributedString(source)
    attributed.foregroundColor = textColor

    guard let regex = tokenRegex, !source.isEmpty else { return attributed }

    let trimmed = source.trimmingCharacters(in: .whitespacesAndNewlines)
    guard trimmed.hasPrefix("{") || trimmed.hasPrefix("[") else { return attributed }

    let fullRange = NSRange(source.startIndex..<source.endIndex, in: source)
    let stringColor = isDark ? Color(red: 0.56, green: 0.84, blue: 0.55) : Color(red: 0.12, green: 0.50, blue: 0.22)
    let numberColor = isDark ? Color(red: 0.96, green: 0.72, blue: 0.44) : Color(red: 0.74, green: 0.36, blue: 0.05)
    let keywordColor = isDark ? Color(red: 0.82, green: 0.62, blue: 0.98) : Color(red: 0.55, green: 0.20, blue: 0.76)

    for match in regex.matches(in: source, range: fullRange) {
      guard let swiftRange = Range(match.range, in: source),
        let attrLower = AttributedString.Index(swiftRange.lowerBound, within: attributed),
        let attrUpper = AttributedString.Index(swiftRange.upperBound, within: attributed)
      else { continue }

      if match.range(at: 1).location != NSNotFound {
        if match.range(at: 2).location != NSNotFound {
          if let keyRange = Range(match.range(at: 1), in: source),
            let keyLower = AttributedString.Index(keyRange.lowerBound, within: attributed),
            let keyUpper = AttributedString.Index(keyRange.upperBound, within: attributed)
          {
            attributed[keyLower..<keyUpper].foregroundColor = accentColor
          }
          if let colonRange = Range(match.range(at: 2), in: source),
            let colonLower = AttributedString.Index(colonRange.lowerBound, within: attributed),
            let colonUpper = AttributedString.Index(colonRange.upperBound, within: attributed)
          {
            attributed[colonLower..<colonUpper].foregroundColor = mutedColor
          }
        } else {
          attributed[attrLower..<attrUpper].foregroundColor = stringColor
        }
      } else if match.range(at: 3).location != NSNotFound {
        attributed[attrLower..<attrUpper].foregroundColor = keywordColor
      } else {
        attributed[attrLower..<attrUpper].foregroundColor = numberColor
      }
    }

    return attributed
  }
}

nonisolated enum MCPElicitationFormSupport {
  static func initialValues(
    for fields: [MCPElicitationField]
  ) -> (text: [String: String], bools: [String: Bool]) {
    var text: [String: String] = [:]
    var bools: [String: Bool] = [:]
    for field in fields {
      if field.kind == .string, !field.allowedValues.isEmpty {
        if case .string(let value)? = field.defaultValue, field.allowedValues.contains(value) {
          text[field.name] = value
        } else if field.isRequired {
          text[field.name] = field.allowedValues.first
        } else {
          text[field.name] = ""
        }
        continue
      }
      switch (field.kind, field.defaultValue) {
      case (.boolean, .bool(let value)):
        bools[field.name] = value
      case (.string, .string(let value)):
        text[field.name] = value
      case (.integer, .number(let value)):
        if let exact = Int(exactly: value) {
          text[field.name] = String(exact)
        } else if value.isFinite {
          text[field.name] = String(value)
        }
      case (.number, .number(let value)):
        if let exact = Int(exactly: value) {
          text[field.name] = String(exact)
        } else if value.isFinite {
          text[field.name] = String(value)
        }
      case (.stringArray, .array(let values)):
        text[field.name] = values.compactMap {
          if case .string(let value) = $0 { return value }
          return nil
        }.joined(separator: ", ")
      default:
        if field.kind == .boolean { bools[field.name] = false }
      }
    }
    return (text, bools)
  }

  static func canSubmit(
    mode: MCPElicitationMode,
    url: URL?,
    fields: [MCPElicitationField],
    textValues: [String: String]
  ) -> Bool {
    guard mode == .form else { return url != nil }
    for field in fields {
      let storedValue = textValues[field.name] ?? ""
      if field.kind == .string, !field.allowedValues.isEmpty {
        if storedValue.isEmpty {
          if field.isRequired { return false }
          continue
        }
        guard field.allowedValues.contains(storedValue) else { return false }
        continue
      }
      let raw = storedValue.trimmingCharacters(in: .whitespacesAndNewlines)
      switch field.kind {
      case .boolean:
        continue
      case .string:
        if field.isRequired, raw.isEmpty { return false }
      case .integer:
        if raw.isEmpty {
          if field.isRequired { return false }
          continue
        }
        guard Int(raw) != nil else { return false }
      case .number:
        if raw.isEmpty {
          if field.isRequired { return false }
          continue
        }
        guard let value = Double(raw), value.isFinite else { return false }
      case .stringArray:
        let items = parseStringArray(raw)
        if items.isEmpty {
          if field.isRequired { return false }
          continue
        }
        if !field.allowedValues.isEmpty,
          !items.allSatisfy(field.allowedValues.contains)
        {
          return false
        }
      }
    }
    return true
  }

  static func responseContent(
    fields: [MCPElicitationField],
    textValues: [String: String],
    boolValues: [String: Bool]
  ) -> [String: JSONValue] {
    var values: [String: JSONValue] = [:]
    for field in fields {
      switch field.kind {
      case .boolean:
        values[field.name] = .bool(boolValues[field.name] ?? false)
      case .integer:
        let raw = (textValues[field.name] ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
        if let value = Int(raw) { values[field.name] = .number(Double(value)) }
      case .number:
        let raw = (textValues[field.name] ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
        if let value = Double(raw), value.isFinite { values[field.name] = .number(value) }
      case .string:
        let value = textValues[field.name] ?? ""
        if !field.allowedValues.isEmpty {
          if !value.isEmpty { values[field.name] = .string(value) }
        } else if !value.isEmpty || field.isRequired {
          values[field.name] = .string(value)
        }
      case .stringArray:
        let items = parseStringArray(textValues[field.name] ?? "")
        if !items.isEmpty || field.isRequired {
          values[field.name] = .array(items.map(JSONValue.string))
        }
      }
    }
    return values
  }

  static func parseStringArray(_ raw: String) -> [String] {
    raw
      .split(separator: ",")
      .map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
      .filter { !$0.isEmpty }
  }
}

private struct MCPElicitationCard: View {
  let request: MCPElicitationRequest
  let resolve: (MCPElicitationDecision) -> Void

  @State private var textValues: [String: String]
  @State private var boolValues: [String: Bool]
  @State private var isResolving = false

  @Environment(\.appFoundationTheme) private var theme

  init(request: MCPElicitationRequest, resolve: @escaping (MCPElicitationDecision) -> Void) {
    self.request = request
    self.resolve = resolve
    let initial = MCPElicitationFormSupport.initialValues(for: request.fields)
    _textValues = State(initialValue: initial.text)
    _boolValues = State(initialValue: initial.bools)
  }

  var body: some View {
    VStack(alignment: .leading, spacing: 12) {
      HStack(alignment: .top, spacing: 10) {
        Image(systemName: "text.bubble.fill")
          .font(.system(size: 15, weight: .semibold))
          .foregroundStyle(theme.accentColor)
          .frame(width: 34, height: 34)
          .background(
            theme.accentColor.opacity(0.14),
            in: RoundedRectangle(cornerRadius: 10, style: .continuous)
          )
          .accessibilityHidden(true)

        VStack(alignment: .leading, spacing: 3) {
          Text("\(request.serverName) needs input")
            .font(.system(size: 14, weight: .semibold))
            .foregroundStyle(theme.primaryForegroundColor)
          Text(request.message)
            .font(.system(size: 13))
            .foregroundStyle(theme.secondaryForegroundColor)
            .fixedSize(horizontal: false, vertical: true)
        }
      }

      switch request.mode {
      case .form:
        formFields
        if !canSubmit && !isResolving {
          Text("Complete all required fields with valid values to continue.")
            .font(.caption2)
            .foregroundStyle(theme.secondaryForegroundColor)
        }
      case .url:
        if let url = request.url {
          VStack(alignment: .leading, spacing: 8) {
            Text("Complete the requested step in your browser, then return here.")
              .font(.caption)
              .foregroundStyle(theme.secondaryForegroundColor)
            Text(url.host ?? url.absoluteString)
              .font(.subheadline.weight(.semibold))
              .foregroundStyle(theme.primaryForegroundColor)
            Text(url.absoluteString)
              .font(.caption)
              .foregroundStyle(theme.secondaryForegroundColor)
              .lineLimit(3)
              .truncationMode(.middle)
              .textSelection(.enabled)
            Link(destination: url) {
              Label("Open \(url.host ?? url.absoluteString)", systemImage: "arrow.up.right.square")
            }
            .buttonStyle(.borderedProminent)
            .tint(theme.accentColor)
          }
        }
      }

      ViewThatFits(in: .horizontal) {
        HStack(spacing: 8) {
          cancelButton
          declineButton
          Spacer()
          submitButton
        }
        VStack(alignment: .trailing, spacing: 8) {
          HStack(spacing: 8) {
            cancelButton
            declineButton
          }
          submitButton
        }
        .frame(maxWidth: .infinity, alignment: .trailing)
      }
      .font(.system(size: 13, weight: .semibold))
      .disabled(isResolving)
    }
    .padding(14)
    .background(theme.surfaceColor, in: RoundedRectangle(cornerRadius: 18, style: .continuous))
    .overlay(
      RoundedRectangle(cornerRadius: 18, style: .continuous)
        .stroke(theme.borderColor, lineWidth: 0.8)
    )
  }

  private func submitDecision(_ decision: MCPElicitationDecision) {
    guard !isResolving else { return }
    isResolving = true
    resolve(decision)
  }

  private var cancelButton: some View {
    Button("Cancel") { submitDecision(.cancel) }
      .buttonStyle(.bordered)
      .tint(theme.secondaryForegroundColor)
  }

  private var declineButton: some View {
    Button("Decline", role: .destructive) { submitDecision(.decline) }
      .buttonStyle(.bordered)
  }

  private var submitButton: some View {
    Button(request.mode == .url ? "Continue" : "Submit") {
      submitDecision(.accept(responseContent()))
    }
    .buttonStyle(.borderedProminent)
    .tint(theme.accentColor)
    .disabled(!canSubmit || isResolving)
  }

  @ViewBuilder
  private var formFields: some View {
    VStack(alignment: .leading, spacing: 10) {
      ForEach(request.fields) { field in
        switch field.kind {
        case .boolean:
          Toggle(
            field.displayName,
            isOn: Binding(
              get: { boolValues[field.name] ?? false },
              set: { boolValues[field.name] = $0 }
            )
          )
          .tint(theme.accentColor)
        case .string where !field.allowedValues.isEmpty:
          Picker(
            field.displayName,
            selection: Binding(
              get: { textValues[field.name] ?? "" },
              set: { textValues[field.name] = $0 }
            )
          ) {
            if !field.isRequired {
              Text("None").tag("")
            }
            ForEach(field.allowedValues, id: \.self) { value in Text(value).tag(value) }
          }
          .tint(theme.accentColor)
        default:
          TextField(
            "",
            text: Binding(
              get: { textValues[field.name] ?? "" },
              set: { textValues[field.name] = $0 }
            ),
            prompt: Text(field.isRequired ? field.displayName : "\(field.displayName) (optional)")
              .foregroundStyle(theme.secondaryForegroundColor.opacity(0.75))
          )
          .font(.subheadline)
          .foregroundStyle(theme.primaryForegroundColor)
          .tint(theme.accentColor)
          .padding(.horizontal, 10)
          .padding(.vertical, 8)
          .background(
            theme.elevatedSurfaceColor,
            in: RoundedRectangle(cornerRadius: 10, style: .continuous)
          )
          .overlay(
            RoundedRectangle(cornerRadius: 10, style: .continuous)
              .stroke(theme.borderColor, lineWidth: 0.75)
          )
          .keyboardType(
            field.kind == .integer || field.kind == .number
              ? .numbersAndPunctuation
              : .default
          )
          if field.kind == .stringArray, !field.allowedValues.isEmpty {
            Text("Allowed: \(field.allowedValues.joined(separator: ", "))")
              .font(.caption2)
              .foregroundStyle(theme.secondaryForegroundColor)
          }
        }
        if let description = field.description, !description.isEmpty {
          Text(description).font(.caption2).foregroundStyle(theme.secondaryForegroundColor)
        }
      }
    }
    .disabled(isResolving)
  }

  private var canSubmit: Bool {
    MCPElicitationFormSupport.canSubmit(
      mode: request.mode,
      url: request.url,
      fields: request.fields,
      textValues: textValues
    )
  }

  private func responseContent() -> [String: JSONValue] {
    MCPElicitationFormSupport.responseContent(
      fields: request.fields,
      textValues: textValues,
      boolValues: boolValues
    )
  }
}

extension JSONValue {
  nonisolated func prettyJSONString() -> String {
    if case .string(let value) = self { return value }
    return formatPrettyJSON(indentLevel: 0)
  }

  private nonisolated func formatPrettyJSON(indentLevel: Int) -> String {
    switch self {
    case .null:
      return "null"
    case .bool(let value):
      return value ? "true" : "false"
    case .number(let value):
      if let exact = Int64(exactly: value) {
        return String(exact)
      }
      return value.isFinite ? String(value) : "null"
    case .string(let value):
      return Self.escapeJSONString(value)
    case .array(let items):
      guard !items.isEmpty else { return "[]" }
      let childIndent = String(repeating: "  ", count: indentLevel + 1)
      let closingIndent = String(repeating: "  ", count: indentLevel)
      let formattedItems = items.map {
        "\(childIndent)\($0.formatPrettyJSON(indentLevel: indentLevel + 1))"
      }
      return "[\n\(formattedItems.joined(separator: ",\n"))\n\(closingIndent)]"
    case .object(let map):
      guard !map.isEmpty else { return "{}" }
      let childIndent = String(repeating: "  ", count: indentLevel + 1)
      let closingIndent = String(repeating: "  ", count: indentLevel)
      let formattedEntries = map.keys.sorted().compactMap { key -> String? in
        guard let value = map[key] else { return nil }
        let escapedKey = Self.escapeJSONString(key)
        let formattedValue = value.formatPrettyJSON(indentLevel: indentLevel + 1)
        return "\(childIndent)\(escapedKey): \(formattedValue)"
      }
      return "{\n\(formattedEntries.joined(separator: ",\n"))\n\(closingIndent)}"
    }
  }

  private nonisolated static func escapeJSONString(_ value: String) -> String {
    var escaped = "\""
    escaped.reserveCapacity(value.count + 2)
    for scalar in value.unicodeScalars {
      switch scalar.value {
      case 0x22: escaped.append("\\\"")
      case 0x5C: escaped.append("\\\\")
      case 0x08: escaped.append("\\b")
      case 0x0C: escaped.append("\\f")
      case 0x0A: escaped.append("\\n")
      case 0x0D: escaped.append("\\r")
      case 0x09: escaped.append("\\t")
      case 0x00..<0x20:
        let hex = String(scalar.value, radix: 16, uppercase: true)
        let padded = String(repeating: "0", count: max(0, 4 - hex.count)) + hex
        escaped.append("\\u\(padded)")
      default:
        escaped.unicodeScalars.append(scalar)
      }
    }
    escaped.append("\"")
    return escaped
  }
}

// MARK: - Empty-state surface (ported from the retired NewChatView)

extension ChatView {
  /// Provider/model resolution for connection setup: project pinning, then
  /// the provider model's resolved default (the single rule —
  /// stored-if-usable → ready → enabled → first, never rewritten).
  var defaultAccount: ProviderAccount? {
    let enabled = providers.accounts.filter(\.isEnabled)

    if let accountID = project?.accountID {
      return enabled.first { $0.id == accountID }
    }
    if let resolved = providers.resolvedDefaultAccount, resolved.isEnabled {
      return resolved
    }
    return enabled.first
  }

  var defaultProvider: ProviderDefinition? {
    guard let account = defaultAccount else { return nil }
    return providers.provider(for: account.providerID)
  }

  var defaultModelID: ModelID? {
    guard let account = defaultAccount else { return nil }
    let models = providers.models(for: account.id).filter(\.isAvailable)

    if let projectModelID = project?.modelID {
      return models.contains(where: { $0.model.id == projectModelID }) ? projectModelID : nil
    }
    if let accountModelID = account.defaultModelID,
      models.contains(where: { $0.model.id == accountModelID })
    {
      return accountModelID
    }
    return models.first?.model.id
  }

  var readiness: ChatReadiness {
    if project == nil, providers.accounts.isEmpty, appModel?.starterPreview.canSend == true {
      return .ready
    }
    guard defaultAccount != nil else { return .noConnection }
    if let account = defaultAccount,
      providerRequiresCredential(account.providerID),
      !providers.credentialAccountIDs.contains(account.id)
    {
      return .missingCredential
    }
    guard defaultModelID != nil else { return .noModel }
    return .ready
  }

  @ViewBuilder
  var emptyStateContent: some View {
    switch readiness {
    case .ready:
      ProgressView()
        .accessibilityLabel("Opening chat")
    case .noConnection, .missingCredential, .noModel:
      setupContent
    }
  }

  /// One hero for every untouched chat — project or not. Project identity
  /// lives in the nav pill only.
  @ViewBuilder
  func existingEmptyState(_ conversation: ChatConversation) -> some View {
    if StarterPreviewTarget.isStarterConversation(conversation), providers.accounts.isEmpty {
      if appModel?.starterPreview.canSend == true {
        StarterPreviewEmptyHero(
          badgeText: appModel?.starterPreview.badgeText ?? "Free",
          isExhausted: false,
          onOpenInfo: { showStarterPreviewInfo = true },
          onAddProvider: {
            BYOKAppAnalytics.track(.connectProviderOpened, dimension: .starterHero)
            showConnections = true
          }
        )
      } else {
        setupContent
      }
    } else if let issue = configurationIssue(conversation) {
      existingIssueCard(issue)
    } else {
      readyChatContent(subline: "Using \(targetLabel(conversation))")
    }
  }

  private func preferredReadyProviderAccount() -> ProviderAccount? {
    let enabled = providers.accounts.filter(\.isEnabled)
    if let resolved = providers.resolvedDefaultAccount, resolved.isEnabled, providers.isReady(resolved) {
      return resolved
    }
    return enabled.first(where: { providers.isReady($0) })
  }

  func migrateStarterConversationToConnectedProviderIfNeeded() {
    guard let conversation,
      StarterPreviewTarget.isStarterConversation(conversation),
      let account = preferredReadyProviderAccount()
    else { return }
    let availableModels = providers.models(for: account.id).filter(\.isAvailable)
    guard
      let modelID = availableModels.first(where: { $0.model.id == account.defaultModelID })?.model.id
        ?? availableModels.first?.model.id
    else { return }
    Task { @MainActor in
      _ = await chats.updateTarget(
        conversationID: conversation.id,
        account: account,
        modelID: modelID,
        systemPrompt: conversation.systemPrompt,
        options: conversation.options
      )
    }
  }

  private func readyChatContent(subline: String?) -> some View {
    VStack(spacing: 18) {
      Image(systemName: "bubble.left.and.bubble.right")
        .font(.system(size: 30, weight: .medium))
        .foregroundStyle(theme.accentColor)
        .accessibilityHidden(true)
      Text("How can I help?")
        .font(.system(size: 30, weight: .semibold))
        .multilineTextAlignment(.center)
      if let subline {
        Text(subline)
          .font(.system(size: 14))
          .foregroundStyle(theme.secondaryForegroundColor)
          .multilineTextAlignment(.center)
      }
    }
    .frame(maxWidth: .infinity)
  }

  /// Configuration-problem variant of the hero for existing conversations —
  /// the old RepairBanner's content in the setup-card visual language.
  private func existingIssueCard(_ issue: String) -> some View {
    VStack(spacing: 16) {
      Image(systemName: "wrench.and.screwdriver")
        .font(.system(size: 32, weight: .medium))
        .foregroundStyle(theme.accentColor)
        .accessibilityHidden(true)
      Text("Finish setting up this chat")
        .font(.system(size: 28, weight: .semibold))
        .multilineTextAlignment(.center)
      Text(issue)
        .font(.system(size: 15))
        .multilineTextAlignment(.center)
        .foregroundStyle(theme.secondaryForegroundColor)
        .frame(maxWidth: 440)

      Button {
        showTargetSettings = true
      } label: {
        Label("Repair Chat Configuration", systemImage: "wrench.and.screwdriver")
          .font(.system(size: 16, weight: .semibold))
          .frame(maxWidth: 320)
          .padding(.vertical, 12)
      }
      .buttonStyle(.borderedProminent)
      .tint(theme.accentColor)
    }
    .frame(maxWidth: .infinity)
  }

  private var setupContent: some View {
    VStack(spacing: 16) {
      Image(systemName: setupIcon)
        .font(.system(size: 32, weight: .medium))
        .foregroundStyle(theme.accentColor)
        .accessibilityHidden(true)
      Text(setupTitle)
        .font(.system(size: 28, weight: .semibold))
        .multilineTextAlignment(.center)
      Text(setupDescription)
        .font(.system(size: 15))
        .multilineTextAlignment(.center)
        .foregroundStyle(theme.secondaryForegroundColor)
        .frame(maxWidth: 440)

      Button { primarySetupAction() } label: {
        Label(primarySetupTitle, systemImage: primarySetupIcon)
          .font(.system(size: 16, weight: .semibold))
          .frame(maxWidth: 320)
          .padding(.vertical, 12)
      }
      .buttonStyle(.borderedProminent)
      .tint(theme.accentColor)

      Text(
        needsProjectDefaultRepair
          ? "Edit this project's defaults to pick another provider account or model, or switch back to App Default."
          : "Connections keep your provider, API key, and default model together in one place."
      )
        .font(.caption)
        .multilineTextAlignment(.center)
        .foregroundStyle(theme.secondaryForegroundColor.opacity(0.72))
        .frame(maxWidth: 420)
    }
    .frame(maxWidth: .infinity)
  }

  private var needsProjectDefaultRepair: Bool {
    (project?.accountID != nil && defaultAccount == nil)
      || (project?.modelID != nil && defaultModelID == nil)
  }

  private var setupIcon: String {
    if needsProjectDefaultRepair {
      return "folder.badge.questionmark"
    }
    switch readiness {
    case .noConnection: return "link"
    case .missingCredential: return "key.slash"
    case .noModel: return "rectangle.stack.badge.plus"
    case .ready: return "bubble.left.and.bubble.right"
    }
  }

  private var setupTitle: String {
    switch readiness {
    case .noConnection:
      if project?.accountID != nil && defaultAccount == nil {
        return "Project connection unavailable"
      }
      return project == nil ? "Connect your AI" : "Set up a connection"
    case .missingCredential:
      return "Finish setting up \(defaultProvider?.displayName ?? defaultAccount?.label ?? "connection")"
    case .noModel:
      if project?.modelID != nil && defaultModelID == nil {
        return "Project model unavailable"
      }
      return "Choose a model"
    case .ready:
      return "How can I help?"
    }
  }

  private var setupDescription: String {
    switch readiness {
    case .noConnection:
      if let project {
        if project.accountID != nil && defaultAccount == nil {
          return "The provider account selected for \(project.name) is unavailable or disabled. Choose another account in project defaults."
        }
        return "Add a connection before starting a chat in \(project.name)."
      }
      return "Connect an AI provider with your own API key to start chatting."
    case .missingCredential:
      return "\(defaultAccount?.label ?? "This connection") needs an API key before it can be used."
    case .noModel:
      if let project, project.modelID != nil {
        return "The model selected for \(project.name) is no longer available. Choose another project model."
      }
      return "Choose a default model for \(defaultAccount?.label ?? "this connection") before starting a chat."
    case .ready:
      return ""
    }
  }

  private var primarySetupTitle: String {
    if needsProjectDefaultRepair {
      return "Edit Project Defaults"
    }
    switch readiness {
    case .noConnection: return "Set Up Connection"
    case .missingCredential, .noModel: return "Open Connections"
    case .ready: return "Start Chatting"
    }
  }

  private var primarySetupIcon: String {
    if needsProjectDefaultRepair {
      return "folder.badge.gearshape"
    }
    switch readiness {
    case .noConnection: return "plus.circle.fill"
    case .missingCredential: return "key.fill"
    case .noModel: return "rectangle.stack.fill"
    case .ready: return "arrow.up.circle.fill"
    }
  }

  private func primarySetupAction() {
    switch readiness {
    case .noConnection, .missingCredential, .noModel:
      if needsProjectDefaultRepair {
        showProjectEditorSheet = true
      } else {
        showConnections = true
      }
    case .ready:
      break
    }
  }

  func providerRequiresCredential(_ providerID: ProviderID) -> Bool {
    guard let provider = providers.provider(for: providerID) else { return true }
    return provider.requiresCredential
  }
}

