import CoreGraphics
import Testing

@testable import BYOKChatRendererCore

struct Slice1BTimelineAndCitationsTests {
  @Test func formatsLockedTimelineSummaryForCompletedAndFailedSteps() {
    let payload = TranscriptActivityTimelinePayload(
      steps: [
        .reasoning(id: "r1", text: "Inspect storage layer first.", isFinal: false),
        .toolCall(
          id: "t1",
          displayName: "GitHub · Search Code",
          argumentsJSON: #"{"query":"ConversationShardPersistence"}"#,
          resultJSON: #"{"matches":3}"#,
          isError: false,
          roundNote: "Checking atomic shard writes."
        ),
        .toolCall(
          id: "t2",
          displayName: "GitHub · Get File",
          argumentsJSON: #"{"path":"missing.swift"}"#,
          resultJSON: #"{"error":"404"}"#,
          isError: true,
          roundNote: ""
        ),
      ],
      isStreaming: false,
      persistedDurationSeconds: 6
    )

    let summary = payload.summaryParts()
    #expect(payload.usesSummaryWrapper)
    #expect(payload.hasFailures)
    #expect(payload.isOrangeTinted)
    #expect(payload.primaryIcon == .brain)
    #expect(summary.primary == "Thought for 6s · 2 tool calls")
    #expect(summary.failureNote == "(1 failed)")
  }

  @Test func unifiesLiveStreamingToolCallsApprovalsAndWebSearchIntoSingleLine() {
    let waitingTimeline = TranscriptActivityTimelinePayload(
      steps: [
        .activeToolCall(
          id: "a1",
          displayName: "Shell · Run Command",
          argumentsJSON: #"{"cmd":"ls"}"#,
          waitingForApproval: true
        )
      ],
      isStreaming: true
    )
    #expect(waitingTimeline.isOrangeTinted)
    #expect(waitingTimeline.primaryIcon == .handRaised)
    #expect(waitingTimeline.summaryParts().primary == "Waiting for approval · Shell · Run Command")
    #expect(waitingTimeline.summaryParts().failureNote == nil)

    let runningTimeline = TranscriptActivityTimelinePayload(
      steps: [
        .activeToolCall(
          id: "a2",
          displayName: "GitHub · Search Code",
          argumentsJSON: "{}",
          waitingForApproval: false
        )
      ],
      isStreaming: true
    )
    #expect(!runningTimeline.isOrangeTinted)
    #expect(runningTimeline.summaryParts().primary == "Running GitHub · Search Code…")

    let searchingTimeline = TranscriptActivityTimelinePayload(
      steps: [
        .webSearch(
          id: "ws1",
          label: "Searching “CoreText CTRunDelegate”",
          status: .searching,
          results: []
        )
      ],
      isStreaming: true
    )
    #expect(searchingTimeline.primaryIcon == .globe)
    #expect(searchingTimeline.summaryParts().primary == "Searching “CoreText CTRunDelegate”")
  }

  @Test func preservesLockedTimelineHierarchyNestedGuideBarsAndCopyRect() async {
    let timeline = TranscriptActivityTimelinePayload(
      steps: [
        .reasoning(id: "r1", text: "Inspect ConversationShardPersistence before summarizing.", isFinal: false),
        .toolCall(
          id: "t1",
          displayName: "GitHub · Search Code",
          argumentsJSON: #"{"query":"atomic"}"#,
          resultJSON: #"{"matches":3}"#,
          isError: false,
          roundNote: "Checking atomic shard writes first."
        ),
        .webSearch(
          id: "w1",
          label: "Searched “Swift 6 CoreText”",
          status: .completed,
          results: [
            TranscriptCitationSource(
              index: 1,
              url: "https://developer.apple.com/documentation/coretext",
              title: "Core Text Documentation"
            )
          ]
        ),
      ],
      isStreaming: false,
      persistedDurationSeconds: 5
    )

    let message = TranscriptInputMessage(
      id: "msg-timeline",
      role: .assistant,
      markdown: "Atomic writes are verified.",
      activityTimeline: timeline
    )
    let blocks = TranscriptFlattener.flatten([message])
    #expect(blocks.count == 2)
    #expect(blocks[0].id.localKey == "timeline")

    let engine = TranscriptLayoutEngine()

    // 1. Collapsed by default: single compact line, no outer guide bar.
    let collapsed = await engine.layoutBlock(
      blocks[0],
      containerWidth: 420,
      theme: .defaultLight,
      displayState: .default
    )
    if case .activityTimeline(let data) = collapsed.payload {
      #expect(data.usesSummaryWrapper)
      #expect(!data.isWrapperExpanded)
      #expect(data.outerGuideBarRect == nil)
      #expect(data.steps.isEmpty)
      // Invariant #1: chevron hugs title text rather than sitting at far right edge.
      if let chevron = data.chevronOrigin {
        #expect(chevron.x < 340)
      } else {
        Issue.record("Expected trailing chevron on summary header")
      }
    } else {
      Issue.record("Expected .activityTimeline layout payload")
    }

    // 2. Top-level expanded: outer 2pt guide bar appears, all sub-items strictly 1-line collapsed.
    let wrapperExpanded = await engine.layoutBlock(
      blocks[0],
      containerWidth: 420,
      theme: .defaultLight,
      displayState: BlockDisplayState(isExpanded: true)
    )
    #expect(wrapperExpanded.totalHeight > collapsed.totalHeight + 40)
    if case .activityTimeline(let data) = wrapperExpanded.payload {
      #expect(data.outerGuideBarRect != nil)
      #expect(data.outerGuideBarRect?.width == 2)
      #expect(data.steps.count == 3)
      for step in data.steps {
        #expect(!step.isExpanded)
        #expect(step.nestedGuideBarRect == nil)
        #expect(step.detailFrame == nil)
      }
    } else {
      Issue.record("Expected .activityTimeline layout payload")
    }

    // 3. Sub-items expanded: nested 2pt guide bars appear on EVERY expanded child,
    //    reasoning shows inline Copy rect, and web search extracts clickable link hit rects.
    let childExpanded = await engine.layoutBlock(
      blocks[0],
      containerWidth: 420,
      theme: .defaultLight,
      displayState: BlockDisplayState(isExpanded: true, expandedStepIDs: ["r1", "t1", "w1"])
    )
    #expect(childExpanded.totalHeight > wrapperExpanded.totalHeight + 80)
    if case .activityTimeline(let data) = childExpanded.payload {
      #expect(data.outerGuideBarRect != nil)
      #expect(data.steps.count == 3)

      let reasoningStep = data.steps[0]
      #expect(reasoningStep.isExpanded)
      #expect(reasoningStep.nestedGuideBarRect?.width == 2)
      #expect(reasoningStep.nestedGuideBarRect?.minX == 30)
      #expect(reasoningStep.copyButtonRect != nil)
      #expect(reasoningStep.expandButtonRect != nil)
      #expect(reasoningStep.copyText == "Inspect ConversationShardPersistence before summarizing.")

      let toolStep = data.steps[1]
      #expect(toolStep.isExpanded)
      #expect(toolStep.nestedGuideBarRect?.width == 2)
      #expect(toolStep.expandButtonRect != nil)
      #expect(toolStep.detailFrame != nil)

      let webStep = data.steps[2]
      #expect(webStep.isExpanded)
      #expect(webStep.nestedGuideBarRect?.width == 2)
      #expect(webStep.detailLinkHitRects.count == 1)
      #expect(webStep.detailLinkHitRects[0].urlString == "https://developer.apple.com/documentation/coretext")
    } else {
      Issue.record("Expected .activityTimeline layout payload")
    }
  }

  @Test func extractsInlineCitationChipsAndEmitsMessageActionsBlock() async {
    let sources = [
      TranscriptCitationSource(
        index: 1,
        url: "https://swift.org",
        title: "Swift.org"
      ),
      TranscriptCitationSource(
        index: 2,
        url: "https://developer.apple.com",
        title: "Apple Developer"
      ),
    ]
    let markdown = "CoreText scales smoothly [1](https://swift.org) on Apple platforms [2](https://developer.apple.com)."

    let message = TranscriptInputMessage(
      id: "msg-cited",
      role: .assistant,
      markdown: markdown,
      sources: sources,
      showActions: true,
      canRegenerate: true,
      modelLabel: "gpt-5.2",
      usageLabel: "1.4k tok"
    )

    let blocks = TranscriptFlattener.flatten([message])
    #expect(blocks.count == 2)
    #expect(blocks[0].id.localKey.hasPrefix("prose"))
    #expect(blocks[1].id.localKey == "actions")
    #expect(blocks[1].isMessageEnd)

    let engine = TranscriptLayoutEngine()
    let proseSnapshot = await engine.layoutBlock(blocks[0], containerWidth: 460, theme: .defaultLight)
    if case .prose(let data) = proseSnapshot.payload {
      #expect(data.inlineCitationChips.count == 2)
      #expect(data.inlineCitationChips[0].index == 1)
      #expect(data.inlineCitationChips[0].urlString == "https://swift.org")
      #expect(data.inlineCitationChips[1].index == 2)
      #expect(data.inlineCitationChips[1].urlString == "https://developer.apple.com")
    } else {
      Issue.record("Expected .prose layout payload with inline citation chips")
    }

    let actionsSnapshot = await engine.layoutBlock(blocks[1], containerWidth: 460, theme: .defaultLight)
    if case .messageActions(let data) = actionsSnapshot.payload {
      #expect(data.payload.canRegenerate)
      #expect(data.payload.showRetry)
      #expect(data.payload.sources.count == 2)
      #expect(data.payload.modelLabel == "gpt-5.2")
      #expect(data.payload.usageLabel == "1.4k tok")
      #expect(actionsSnapshot.totalHeight > 30)
    } else {
      Issue.record("Expected .messageActions layout payload")
    }
  }

  @Test func mergesMarkdownLinksIntoActionSourcesAndDeduplicatesAgainstStructuredCitations() async {
    let structured = [
      TranscriptCitationSource(index: 1, url: "https://swift.org/", title: "Swift.org")
    ]
    let markdown = "See [Swift](https://swift.org) and [Apple CoreText](https://developer.apple.com/documentation/coretext) for details."
    let message = TranscriptInputMessage(
      id: "msg-merged-sources",
      role: .assistant,
      markdown: markdown,
      sources: structured,
      showActions: true,
      copyableReasoning: "Checked docs first.",
      canSaveToLibrary: true,
      canSaveImages: false,
      canExportMarkdown: true
    )

    let blocks = TranscriptFlattener.flatten([message])
    let actionsBlock = blocks.first { $0.id.localKey == "actions" }
    #expect(actionsBlock != nil)

    if case .messageActions(let payload) = actionsBlock?.kind {
      #expect(payload.sources.count == 2)
      #expect(payload.sources[0].url == "https://swift.org/")
      #expect(payload.sources[1].url == "https://developer.apple.com/documentation/coretext")
      #expect(payload.sources[1].title == "Apple CoreText")
      #expect(payload.copyableReasoning == "Checked docs first.")
      #expect(payload.canSaveToLibrary)
      #expect(payload.canExportMarkdown)
    } else {
      Issue.record("Expected .messageActions block with merged sources")
    }
  }

  @Test func emitsStatusNoticesForFailedCancelledInterruptedAndStreamingMessages() async {
    let failed = TranscriptInputMessage(
      id: "msg-failed",
      role: .assistant,
      markdown: "",
      status: .failed,
      errorMessage: "Rate limit exceeded.",
      errorContext: "Anthropic · Claude Sonnet 4.5",
      showActions: true,
      showRetry: true,
      canRegenerate: true
    )
    let cancelled = TranscriptInputMessage(
      id: "msg-cancelled",
      role: .assistant,
      markdown: "Partial answer",
      status: .cancelled,
      showActions: true
    )
    let interrupted = TranscriptInputMessage(
      id: "msg-interrupted",
      role: .assistant,
      markdown: "Halfway through",
      status: .interrupted,
      errorMessage: "Response interrupted",
      showActions: true
    )
    let thinking = TranscriptInputMessage(
      id: "msg-thinking",
      role: .assistant,
      markdown: "",
      isStreaming: true,
      status: .streaming,
      streamingPlaceholderLabel: "Thinking…"
    )
    let userWithActions = TranscriptInputMessage(
      id: "msg-user",
      role: .user,
      markdown: "Hello world",
      showActions: true,
      canEdit: true,
      canExportMarkdown: true
    )

    let engine = TranscriptLayoutEngine()

    let failedBlocks = TranscriptFlattener.flatten([failed])
    #expect(failedBlocks.count == 2)
    #expect(failedBlocks[0].id.localKey == "status")
    #expect(failedBlocks[1].id.localKey == "actions")
    let failedSnap = await engine.layoutBlock(failedBlocks[0], containerWidth: 420, theme: .defaultLight)
    if case .messageError(let data) = failedSnap.payload {
      #expect(data.kind == .failed)
      #expect(data.contextFrame != nil)
      #expect(data.barRect.width > 0)
    } else {
      Issue.record("Expected .failed ErrorBannerLayoutData with contextFrame")
    }
    if case .messageActions(let payload) = failedBlocks[1].kind {
      #expect(payload.isFailed)
      #expect(payload.showRetry)
      #expect(payload.canRegenerate)
    } else {
      Issue.record("Expected .messageActions on failed message with empty content")
    }

    let cancelledBlocks = TranscriptFlattener.flatten([cancelled])
    let cancelledStatus = cancelledBlocks.first { $0.id.localKey == "status" }
    #expect(cancelledStatus != nil)
    if let cancelledStatus {
      let snap = await engine.layoutBlock(cancelledStatus, containerWidth: 420, theme: .defaultLight)
      if case .messageError(let data) = snap.payload {
        #expect(data.kind == .cancelled)
        #expect(data.capsuleRect != nil)
      } else {
        Issue.record("Expected .cancelled capsule layout")
      }
    }

    let interruptedBlocks = TranscriptFlattener.flatten([interrupted])
    let interruptedStatus = interruptedBlocks.first { $0.id.localKey == "status" }
    #expect(interruptedStatus != nil)
    if let interruptedStatus {
      let snap = await engine.layoutBlock(interruptedStatus, containerWidth: 420, theme: .defaultLight)
      if case .messageError(let data) = snap.payload {
        #expect(data.kind == .interrupted)
        #expect(data.capsuleRect != nil)
      } else {
        Issue.record("Expected .interrupted capsule layout")
      }
    }

    let thinkingBlocks = TranscriptFlattener.flatten([thinking])
    #expect(thinkingBlocks.count == 1)
    let thinkingSnap = await engine.layoutBlock(thinkingBlocks[0], containerWidth: 420, theme: .defaultLight)
    if case .messageError(let data) = thinkingSnap.payload {
      #expect(data.kind == .streamingPlaceholder)
      #expect(data.iconRect != nil)
    } else {
      Issue.record("Expected .streamingPlaceholder layout")
    }

    let userBlocks = TranscriptFlattener.flatten([userWithActions])
    #expect(userBlocks.count == 2)
    #expect(userBlocks[0].id.localKey.hasPrefix("user"))
    #expect(userBlocks[1].id.localKey == "actions")
    if case .messageActions(let payload) = userBlocks[1].kind {
      #expect(payload.role == .user)
      #expect(payload.canEdit)
      #expect(payload.canExportMarkdown)
    } else {
      Issue.record("Expected .messageActions block for user message when showActions is true")
    }
  }
}
