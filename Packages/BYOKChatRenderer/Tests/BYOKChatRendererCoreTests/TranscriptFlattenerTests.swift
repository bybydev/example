import Foundation
import Testing

@testable import BYOKChatRendererCore

struct TranscriptFlattenerTests {
  @Test func extractsUserProseCodeTableAndDisplayMathBlocks() {
    let user = TranscriptInputMessage(
      id: "msg-u1",
      role: .user,
      markdown: "Show me Swift code, a table, and an equation."
    )
    let assistant = TranscriptInputMessage(
      id: "msg-a1",
      role: .assistant,
      markdown: """
      # Overview

      Here is inline math $E = mc^2$ and a [link](https://example.com).

      ```swift
      let x = 42
      ```

      | Metric | Value |
      | :--- | ---: |
      | FPS | 120 |

      $$
      \\frac{a}{b} + c = d
      $$

      Final summary paragraph.
      """
    )

    let blocks = TranscriptFlattener.flatten([user, assistant])
    #expect(blocks.count == 6)

    if case .userBubble(let text) = blocks[0].kind {
      #expect(text == "Show me Swift code, a table, and an equation.")
    } else {
      Issue.record("Expected userBubble at index 0")
    }

    if case .prose(let payload) = blocks[1].kind {
      #expect(payload.elements.count == 2)
    } else {
      Issue.record("Expected prose at index 1")
    }

    if case .codeBlock(let language, let code) = blocks[2].kind {
      #expect(language == "swift")
      #expect(code == "let x = 42")
    } else {
      Issue.record("Expected codeBlock at index 2")
    }

    if case .table(let table) = blocks[3].kind {
      #expect(table.columnCount == 2)
      #expect(table.rows.count == 1)
    } else {
      Issue.record("Expected table at index 3")
    }

    if case .displayMath(let latex) = blocks[4].kind {
      #expect(latex == "\\frac{a}{b} + c = d")
    } else {
      Issue.record("Expected displayMath at index 4")
    }

    if case .prose = blocks[5].kind {
      #expect(blocks[5].isMessageEnd)
    } else {
      Issue.record("Expected trailing prose at index 5")
    }
  }

  @Test func preservesStablePrefixIDsAndHashesDuringStreaming() {
    let messageID = "stream-msg-1"
    let stage1 = TranscriptInputMessage(
      id: messageID,
      role: .assistant,
      markdown: """
      Intro paragraph with **bold** text.

      ```swift
      print("hello")
      ```

      Streaming tail start
      """,
      isStreaming: true
    )
    let stage2 = TranscriptInputMessage(
      id: messageID,
      role: .assistant,
      markdown: """
      Intro paragraph with **bold** text.

      ```swift
      print("hello")
      ```

      Streaming tail start and more tokens arriving smoothly.
      """,
      isStreaming: true
    )

    let blocks1 = TranscriptFlattener.flatten([stage1])
    let blocks2 = TranscriptFlattener.flatten([stage2])

    #expect(blocks1.count == 3)
    #expect(blocks2.count == 3)

    // Prefix blocks 0 and 1 must keep identical IDs and contentHashes.
    #expect(blocks1[0].id == blocks2[0].id)
    #expect(blocks1[0].contentHash == blocks2[0].contentHash)
    #expect(blocks1[1].id == blocks2[1].id)
    #expect(blocks1[1].contentHash == blocks2[1].contentHash)
    #expect(!blocks2[0].isStreamingTail)
    #expect(!blocks2[1].isStreamingTail)

    // Tail block keeps its ID while updating its contentHash and staying marked as tail.
    #expect(blocks1[2].id == blocks2[2].id)
    #expect(blocks1[2].contentHash != blocks2[2].contentHash)
    #expect(blocks2[2].isStreamingTail)
  }

  @Test func chunksLongProseAtNaturalBlockBoundaries() {
    let paragraphs = (0..<12).map { index in
      "Paragraph \(index): " + String(repeating: "Block virtualization avoids giant cells. ", count: 14)
    }.joined(separator: "\n\n")

    let message = TranscriptInputMessage(
      id: "long-prose",
      role: .assistant,
      markdown: paragraphs
    )
    let blocks = TranscriptFlattener.flatten([message], maxProseChunkCharacters: 1_200)
    #expect(blocks.count >= 3)
    for block in blocks {
      if case .prose(let payload) = block.kind {
        #expect(!payload.elements.isEmpty)
      } else {
        Issue.record("Expected prose chunk")
      }
    }
  }

  @Test func preservesDollarSignsInsideCodeFences() {
    let message = TranscriptInputMessage(
      id: "code-dollars",
      role: .assistant,
      markdown: """
      ```bash
      $$
      echo "$HOME"
      $$
      ```
      """
    )
    let blocks = TranscriptFlattener.flatten([message])
    #expect(blocks.count == 1)
    if case .codeBlock(let lang, let code) = blocks[0].kind {
      #expect(lang == "bash")
      #expect(code.contains("$$"))
    } else {
      Issue.record("Display math inside code fence must remain codeBlock")
    }
  }

  @Test func incrementalFlattenerReusesUnchangedMessagesAndPrunesOnSwitch() {
    var flattener = IncrementalTranscriptFlattener()
    var conversation = TranscriptStressFixture.make200MessageStressFixture()

    let initialBlocks = flattener.flatten(conversation)
    #expect(initialBlocks.count >= 1_000)
    #expect(flattener.lastCacheHits == 0)
    #expect(flattener.lastCacheMisses == 200)

    // Mutate only the last message (simulating a streaming token flush).
    let last = conversation[conversation.count - 1]
    conversation[conversation.count - 1] = TranscriptInputMessage(
      id: last.id,
      role: last.role,
      markdown: last.markdown + "\n\nAppended streaming token.",
      isStreaming: true
    )

    let streamedBlocks = flattener.flatten(conversation)
    #expect(flattener.lastCacheHits == 199)
    #expect(flattener.lastCacheMisses == 1)
    #expect(streamedBlocks.count >= initialBlocks.count)
    #expect(streamedBlocks.last?.isStreamingTail == true)

    // Switching to a different conversation prunes stale cached entries cleanly.
    let otherConversation = [
      TranscriptInputMessage(id: "other-1", role: .user, markdown: "New chat")
    ]
    let otherBlocks = flattener.flatten(otherConversation)
    #expect(otherBlocks.count == 1)
    #expect(flattener.lastCacheHits == 0)
    #expect(flattener.lastCacheMisses == 1)
  }
}
