import CoreGraphics
import CoreText
import Foundation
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
    #expect(payload.primaryIcon == .activity)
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
    #expect(searchingTimeline.primaryIcon == .activity)
    #expect(searchingTimeline.summaryParts().primary == "Searching “CoreText CTRunDelegate”")
  }

  @Test func preservesSingleRailHierarchyFlushDetailsAndLinks() async {
    let timeline = TranscriptActivityTimelinePayload(
      steps: [
        .reasoning(
          id: "r1",
          text: "Inspect ConversationShardPersistence before summarizing.\nVerify atomic shard writes and recovery.",
          isFinal: false
        ),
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

    // 2. Top-level expanded: 1pt connecting line appears, all sub-items strictly 1-line collapsed.
    let wrapperExpanded = await engine.layoutBlock(
      blocks[0],
      containerWidth: 420,
      theme: .defaultLight,
      displayState: BlockDisplayState(isExpanded: true)
    )
    #expect(wrapperExpanded.totalHeight > collapsed.totalHeight + 40)
    if case .activityTimeline(let data) = wrapperExpanded.payload {
      #expect(data.outerGuideBarRect != nil)
      #expect(data.outerGuideBarRect?.width == 1)
      #expect(data.outerGuideBarRect?.midX == data.iconRect?.midX)
      #expect(data.connectingSegments.count == 3)
      #expect(data.steps.count == 3)
      for step in data.steps {
        #expect(step.nodeRect?.width == 6)
        #expect(step.nodeRect?.midX == data.iconRect?.midX)
        #expect(step.titleOrigin.x == data.titleOrigin?.x)
        if let node = step.nodeRect {
          #expect(data.connectingSegments.allSatisfy { !$0.intersects(node) })
        }
        #expect(!step.isExpanded)
        #expect(step.nestedGuideBarRect == nil)
        #expect(step.detailFrame == nil)
      }
    } else {
      Issue.record("Expected .activityTimeline layout payload")
    }

    // 3. Sub-items expanded: single 1pt rail only (no inner bar), details flush under title,
    //    reasoning expands directly without Copy/Expand buttons, and rail extends beside the last expanded step.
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
      #expect(reasoningStep.nestedGuideBarRect == nil)
      #expect(reasoningStep.titleOrigin.x == data.titleOrigin?.x)
      #expect(reasoningStep.copyButtonRect == nil)
      #expect(reasoningStep.expandButtonRect == nil)
      #expect(reasoningStep.detailExpandHitRects.isEmpty)

      let toolStep = data.steps[1]
      #expect(toolStep.isExpanded)
      #expect(toolStep.nestedGuideBarRect == nil)
      #expect(toolStep.detailOrigin?.x == toolStep.titleOrigin.x)
      #expect(toolStep.expandButtonRect != nil)
      #expect(toolStep.detailFrame != nil)

      let webStep = data.steps[2]
      #expect(webStep.isExpanded)
      #expect(webStep.nestedGuideBarRect == nil)
      #expect(webStep.detailOrigin?.x == webStep.titleOrigin.x)
      if let railMaxY = data.outerGuideBarRect?.maxY, let nodeMaxY = webStep.nodeRect?.maxY {
        #expect(railMaxY > nodeMaxY)
      } else {
        Issue.record("Expected outer rail to extend past the last expanded node")
      }
      #expect(data.connectingSegments.count == 4)
      #expect(webStep.detailLinkHitRects.count == 1)
      #expect(webStep.detailLinkHitRects[0].urlString == "https://developer.apple.com/documentation/coretext")
    } else {
      Issue.record("Expected .activityTimeline layout payload")
    }
  }

  private func layoutTimeline(
    _ steps: [TranscriptActivityStep],
    streaming: Bool = false,
    expanded: Set<String> = [],
    showAllSteps: Bool = false,
    containerWidth: CGFloat = 280
  ) async throws -> ActivityTimelineLayoutData {
    let message = TranscriptInputMessage(
      id: "activity", role: .assistant, markdown: "",
      activityTimeline: TranscriptActivityTimelinePayload(steps: steps, isStreaming: streaming)
    )
    let block = try #require(TranscriptFlattener.flatten([message]).first)
    let snapshot = await TranscriptLayoutEngine().layoutBlock(
      block,
      containerWidth: containerWidth,
      theme: .defaultLight,
      displayState: BlockDisplayState(
        isExpanded: steps.count > 1,
        expandedStepIDs: expanded,
        isShowingAllTimelineSteps: showAllSteps
      )
    )
    guard case .activityTimeline(let data) = snapshot.payload else {
      throw TimelineError.missingTimeline
    }
    return data
  }

  private enum TimelineError: Error { case missingTimeline }

  @Test func reasoningCollapsesBlankParagraphsOnlyForInlineDisplay() async throws {
    let raw = "\r\nFirst\r\n \t\r\n\r\nSecond\nThird\n\n"
    let compact = "First\nSecond\nThird"
    #expect(CoreTextLayouter.reasoningDisplayText(raw) == compact)
    #expect(CoreTextLayouter.reasoningDisplayText(" \n\t\n") == "")
    let original = try await layoutTimeline([.reasoning(id: "r", text: raw, isFinal: true)], expanded: ["r"])
    let normalized = try await layoutTimeline([.reasoning(id: "r", text: compact, isFinal: true)], expanded: ["r"])
    let step = try #require(original.steps.first)
    let detail = try #require(step.detailFrame)
    #expect(detail.size.height == normalized.steps.first?.detailFrame?.size.height)
    #expect(step.copyButtonRect == nil)
    #expect(step.expandText == raw)
  }

  @Test func reasoningPreservesCodeSpacing() {
    let fenced = "````swift\nlet x = 1\n\n```\n \t\nprint(x)\n````"
    let indented = "    first()\n\n    second()"
    let streaming = "~~~js\nlet x = 1\n\nconsole.log(x)"
    let raw = "Start\n\n\(fenced)\n\n\(indented)\n\n\(streaming)"
    #expect(CoreTextLayouter.reasoningDisplayText(raw) == "Start\n\(fenced)\n\(indented)\n\(streaming)")
  }

  @Test func standaloneReasoningKeepsOneSparkleSlot() async throws {
    let steps: [TranscriptActivityStep] = [.reasoning(id: "r", text: "Inspect", isFinal: true)]
    let live = try await layoutTimeline(steps, streaming: true)
    let complete = try await layoutTimeline(steps, expanded: ["r"])
    #expect(!live.usesSummaryWrapper)
    #expect(live.connectingSegments.isEmpty)
    #expect(live.headerIconRect?.width == 14)
    #expect(live.headerIconRect == complete.headerIconRect)
    #expect(live.steps.first?.icon == .activity)
    #expect(TimelineMotion(timeline: live, theme: .defaultLight)?.sparkle == live.headerIconRect)
    #expect(TimelineMotion(timeline: complete, theme: .defaultLight) == nil)
    #expect(complete.steps.first?.nestedGuideBarRect == nil)
    #expect(complete.outerGuideBarRect?.width == 1)
    #expect(complete.outerGuideBarRect?.midX == complete.headerIconRect?.midX)
    #expect(complete.connectingSegments.count == 1)
    #expect(complete.steps.first?.detailOrigin?.x == complete.steps.first?.titleOrigin.x)
  }

  @Test func approvalStopsRotationWhileOtherRunningNodesStillPulse() async throws {
    let running = TranscriptActivityStep.activeToolCall(
      id: "a", displayName: "Read File", argumentsJSON: "{}", waitingForApproval: false
    )
    let waiting = TranscriptActivityStep.activeToolCall(
      id: "b", displayName: "Update File", argumentsJSON: "{}", waitingForApproval: true
    )
    let single = try await layoutTimeline([waiting], streaming: true)
    #expect(single.primaryIcon == .handRaised)
    #expect(TimelineMotion(timeline: single, theme: .defaultLight) == nil)

    let mixed = try await layoutTimeline([running, waiting], streaming: true)
    let motion = try #require(TimelineMotion(timeline: mixed, theme: .defaultLight))
    #expect(motion.sparkle == nil)
    #expect(motion.centers.count == 1)
    #expect(motion.centers.first == mixed.steps.first?.nodeCenterRect)
    #expect(mixed.steps.last?.isOrangeTinted == true)
    #expect(mixed.steps.first?.nodeRect?.width == 8)

    let both = try await layoutTimeline([
      running, .activeToolCall(id: "b", displayName: "Update File", argumentsJSON: "{}", waitingForApproval: false),
    ], streaming: true)
    let resumed = try #require(TimelineMotion(timeline: both, theme: .defaultLight))
    #expect(resumed.sparkle == both.headerIconRect)
    #expect(resumed.centers.count == 2)
  }

  @Test func narrationHasNoNodeAndLongFailureReservesActions() async throws {
    let before = TranscriptActivityStep.narration(id: "before", text: "Starting.")
    let after = TranscriptActivityStep.narration(id: "after", text: "Finished.")
    let narration = try await layoutTimeline([before, after])
    #expect(narration.outerGuideBarRect == nil)
    #expect(narration.connectingSegments.isEmpty)

    let failed = TranscriptActivityStep.toolCall(
      id: "tool", displayName: String(repeating: "Long tool name ", count: 10),
      argumentsJSON: "{}", resultJSON: "Denied", isError: true, roundNote: ""
    )
    let data = try await layoutTimeline([before, failed, after], expanded: ["tool"])
    let tool = try #require(data.steps.first { $0.stepID == "tool" })
    #expect(data.connectingSegments.count == 2)
    if let railMaxY = data.outerGuideBarRect?.maxY, let nodeMaxY = tool.nodeRect?.maxY {
      #expect(railMaxY > nodeMaxY)
    } else {
      Issue.record("Expected outer rail to extend alongside expanded final node")
    }
    #expect(data.steps.first?.titleOrigin.x == tool.titleOrigin.x)
    #expect(tool.isOrangeTinted)
    #expect(tool.statusText == "Failed")
    #expect(tool.statusIconRect != nil)
    #expect(tool.chevronOrigin != nil)
    let expand = try #require(tool.expandButtonRect)
    #expect(expand.maxX <= 280 - 18)
    #expect(expand.minX > tool.headerRect.maxX)
  }

  @Test func embeddedReasoningUsesExcerptAsTitleAndClipsLongThoughts() async throws {
    let shortThought = TranscriptActivityStep.reasoning(
      id: "r-short",
      text: "Summarize the findings.",
      isFinal: false
    )
    let mediumThought = TranscriptActivityStep.reasoning(
      id: "r-med",
      text: "## Check permissions\nVerify branch protection before updating.",
      isFinal: false
    )
    let longText = (1...16).map { "Reasoning step \($0) inspecting persistence guarantees." }.joined(separator: "\n")
    let longThought = TranscriptActivityStep.reasoning(
      id: "r-long",
      text: longText,
      isFinal: false
    )

    let collapsed = try await layoutTimeline([shortThought, mediumThought, longThought], containerWidth: 380)
    let cShort = try #require(collapsed.steps.first { $0.stepID == "r-short" })
    let cMed = try #require(collapsed.steps.first { $0.stepID == "r-med" })
    let cLong = try #require(collapsed.steps.first { $0.stepID == "r-long" })
    #expect(cShort.titleText == "Summarize the findings.")
    #expect(!cShort.isExpandable)
    #expect(cShort.chevronOrigin == nil)
    #expect(cMed.titleText == "Check permissions Verify branch protection before updating.")
    #expect(cMed.isExpandable)
    #expect(cMed.chevronOrigin != nil)
    #expect(cLong.isExpandable)
    #expect(collapsed.outerGuideBarRect?.maxY == cLong.nodeRect?.midY)

    let expanded = try await layoutTimeline(
      [shortThought, mediumThought, longThought],
      expanded: ["r-med", "r-long"],
      containerWidth: 380
    )
    let eMed = try #require(expanded.steps.first { $0.stepID == "r-med" })
    let eLong = try #require(expanded.steps.first { $0.stepID == "r-long" })
    #expect(eMed.isExpanded)
    #expect(eMed.nestedGuideBarRect == nil)
    #expect(eMed.copyButtonRect == nil)
    #expect(eMed.expandButtonRect == nil)
    #expect(eMed.detailExpandHitRects.isEmpty)
    #expect(eLong.isExpanded)
    #expect(eLong.detailExpandHitRects.count == 1)
    #expect(eLong.expandText == longText)
    if let railMaxY = expanded.outerGuideBarRect?.maxY, let nodeMaxY = eLong.nodeRect?.maxY {
      #expect(railMaxY > nodeMaxY)
    } else {
      Issue.record("Expected outer rail to extend alongside expanded final reasoning step")
    }
  }

  @Test func foldsLongRunsWhilePinningFailuresActiveStepsAndTail() async throws {
    let atThreshold: [TranscriptActivityStep] = (0..<CoreTextLayouter.timelineFoldThreshold).map { i in
      .toolCall(
        id: "s\(i)", displayName: "GitHub · Read File",
        argumentsJSON: #"{"path":"File\#(i).swift"}"#, resultJSON: "{}", isError: false, roundNote: ""
      )
    }
    let notFolded = try await layoutTimeline(atThreshold)
    #expect(notFolded.foldRows.isEmpty)
    #expect(notFolded.hiddenStepCount == 0)
    #expect(notFolded.steps.count == CoreTextLayouter.timelineFoldThreshold)

    // 14 steps with a failure at index 4 (earlier in the run) and a running step at index 13.
    var longSteps: [TranscriptActivityStep] = (0..<13).map { i in
      .toolCall(
        id: "t\(i)",
        displayName: "GitHub · Read File",
        argumentsJSON: #"{"path":"Sources/File\#(i).swift"}"#,
        resultJSON: #"{"ok":true}"#,
        isError: i == 4,
        roundNote: ""
      )
    }
    longSteps.append(
      .activeToolCall(
        id: "t13",
        displayName: "GitHub · Search Code",
        argumentsJSON: #"{"query":"TimelineMotion"}"#,
        waitingForApproval: false
      )
    )

    let folded = try await layoutTimeline(longSteps, streaming: true)
    #expect(folded.foldRows.count == 2)
    #expect(folded.foldRows[0].hiddenCount == 4)
    #expect(folded.foldRows[0].labelText == "Show 4 earlier steps")
    #expect(folded.foldRows[1].hiddenCount == 5)
    #expect(folded.foldRows[1].labelText == "Show 5 hidden steps")
    #expect(folded.hiddenStepCount == 9)
    #expect(folded.steps.map(\.stepID) == ["t4", "t10", "t11", "t12", "t13"])

    for foldRow in folded.foldRows {
      #expect(foldRow.markerRect.midX == folded.iconRect?.midX)
      #expect(foldRow.labelOrigin.x == folded.titleOrigin?.x)
      #expect(folded.connectingSegments.allSatisfy { !$0.intersects(foldRow.markerRect) })
    }
    #expect(folded.outerGuideBarRect?.maxY == folded.steps.last?.nodeRect?.midY)

    let expandedAll = try await layoutTimeline(longSteps, streaming: true, showAllSteps: true)
    #expect(expandedAll.foldRows.isEmpty)
    #expect(expandedAll.hiddenStepCount == 0)
    #expect(expandedAll.steps.count == 14)

    let collapsedState = BlockDisplayState(isExpanded: true, isShowingAllTimelineSteps: false)
    let allState = BlockDisplayState(isExpanded: true, isShowingAllTimelineSteps: true)
    #expect(collapsedState.stateHash != allState.stateHash)
  }

  @Test func extractsConciseOneLineToolHintsAndPreservesNarrowFailureControls() async throws {
    #expect(
      CoreTextLayouter.toolArgumentHint(
        from: #"{"file_path":"/Users/dev/BYOKchat/Core/ChatRuntime.swift"}"#,
        displayName: "Read File"
      ) == "Core/ChatRuntime.swift"
    )
    #expect(
      CoreTextLayouter.toolArgumentHint(
        from: #"{"url":"https://www.developer.apple.com/documentation/coretext"}"#,
        displayName: "Fetch URL"
      ) == "developer.apple.com"
    )
    #expect(
      CoreTextLayouter.toolArgumentHint(
        from: #"{"query":"ConversationShardPersistence\n  atomic"}"#,
        displayName: "Search Code"
      ) == "ConversationShardPersistence atomic"
    )
    #expect(CoreTextLayouter.toolArgumentHint(from: "{not valid json", displayName: "Tool") == nil)
    #expect(CoreTextLayouter.toolArgumentHint(from: "{}", displayName: "Tool") == nil)

    let failed = TranscriptActivityStep.toolCall(
      id: "narrow-fail",
      displayName: "GitHub · Update File",
      argumentsJSON: #"{"file_path":"Sources/BYOKchatProviderCore/ChatRuntime.swift"}"#,
      resultJSON: #"{"message":"Protected branch"}"#,
      isError: true,
      roundNote: ""
    )
    let data = try await layoutTimeline(
      [.reasoning(id: "r0", text: "Check branch.", isFinal: false), failed],
      expanded: ["narrow-fail"],
      containerWidth: 260
    )
    let tool = try #require(data.steps.first { $0.stepID == "narrow-fail" })
    #expect(tool.subtitleText == "ChatRuntime.swift")
    #expect(tool.statusIconRect != nil)
    #expect(tool.chevronOrigin != nil)
    let expand = try #require(tool.expandButtonRect)
    #expect(expand.maxX <= 260 - 18)
    #expect(expand.minX > tool.headerRect.maxX)
  }

  @Test func truncatesLargeInlinePayloadsWhilePreservingFullExpandText() async throws {
    let shortResult = #"{"matches":3}"#
    let shortPreview = CoreTextLayouter.truncatedPayloadPreview(shortResult)
    #expect(!shortPreview.isTruncated)
    #expect(shortPreview.preview == shortResult)

    let manyLines = (1...40).map { #"  "line_\#($0)": "value""# }.joined(separator: "\n")
    let linePreview = CoreTextLayouter.truncatedPayloadPreview(manyLines)
    #expect(linePreview.isTruncated)
    #expect(linePreview.omittedLineCount == 40 - CoreTextLayouter.timelinePayloadMaxLines)

    let hugeMinified = #"{"blob":""# + String(repeating: "a", count: 3_000) + #""}"#
    let charPreview = CoreTextLayouter.truncatedPayloadPreview(hugeMinified)
    #expect(charPreview.isTruncated)
    #expect(charPreview.preview.count <= CoreTextLayouter.timelinePayloadMaxCharacters)

    let tool = TranscriptActivityStep.toolCall(
      id: "big",
      displayName: "GitHub · Read File",
      argumentsJSON: #"{"path":"Huge.json"}"#,
      resultJSON: manyLines,
      isError: false,
      roundNote: ""
    )
    let active = TranscriptActivityStep.activeToolCall(
      id: "active-big",
      displayName: "Shell · Run",
      argumentsJSON: hugeMinified,
      waitingForApproval: false
    )
    let data = try await layoutTimeline([tool, active], streaming: true, expanded: ["big", "active-big"])
    let bigStep = try #require(data.steps.first { $0.stepID == "big" })
    let activeStep = try #require(data.steps.first { $0.stepID == "active-big" })
    #expect(bigStep.expandText?.contains("line_40") == true)
    #expect(bigStep.detailExpandHitRects.count == 1)
    #expect(activeStep.expandButtonRect != nil)
    #expect(activeStep.expandText?.contains(hugeMinified) == true)
    #expect(activeStep.detailExpandHitRects.count == 1)
  }

  @Test func prettyPrintsValidJSONAndAppliesMutedHighlightingWithoutTouchingPlainText() {
    let pretty = CoreTextLayouter.prettyPrintedJSONIfValid(#"{"b":2,"a":"https://swift.org","ok":true}"#)
    #expect(pretty.contains("\n"))
    #expect(pretty.contains(#""a" : "https://swift.org""#))
    #expect(!pretty.contains(#"\/"#))
    #expect(CoreTextLayouter.prettyPrintedJSONIfValid("plain error text") == "plain error text")

    let colorKey = NSAttributedString.Key(kCTForegroundColorAttributeName as String)
    let baseColor = TranscriptTheme.defaultLight.textPrimaryRGBA.cgColor
    let attr = NSMutableAttributedString(
      string: pretty,
      attributes: [colorKey: baseColor]
    )
    CoreTextLayouter.applyMutedJSONHighlighting(to: attr, theme: .defaultLight)

    var distinctColors = Set<String>()
    attr.enumerateAttribute(
      colorKey,
      in: NSRange(location: 0, length: attr.length),
      options: []
    ) { value, _, _ in
      guard let value else { return }
      let cgColor = value as! CGColor
      if let comps = cgColor.components {
        distinctColors.insert(comps.map { String(format: "%.2f", $0) }.joined(separator: ","))
      }
    }
    // Keys, strings, literals, and punctuation produce distinct muted colors.
    #expect(distinctColors.count >= 4)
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
      #expect(data.iconRect?.width == 14)
      #expect(TimelineMotion(placeholder: data, theme: .defaultLight)?.sparkle == data.iconRect)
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
