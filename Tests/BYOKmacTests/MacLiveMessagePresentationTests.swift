import BYOKchatProviderCore
import Foundation
import Testing

@testable import BYOKmac

@Suite("macOS live message presentation")
struct MacLiveMessagePresentationTests {
  @Test("Applying streaming updates resolves onto stored assistant messages")
  @MainActor
  func applyAndResolveLiveState() {
    let presentation = MacLiveMessagePresentation(messageID: "test-message")
    let changed = presentation.apply(
      content: "Newest answer",
      reasoning: "Step 1: analyze input",
      usage: nil
    )
    #expect(changed)
    #expect(presentation.content == "Newest answer")
    #expect(presentation.reasoning == "Step 1: analyze input")

    let unchanged = presentation.apply(
      content: "Newest answer",
      reasoning: "Step 1: analyze input",
      usage: nil
    )
    #expect(!unchanged)

    let stored = ChatMessage(id: "test-message", role: .assistant, content: "", status: .pending)
    let resolved = presentation.resolve(stored)
    #expect(resolved.content == "Newest answer")
    #expect(resolved.reasoning == "Step 1: analyze input")
    #expect(resolved.status == .streaming)
  }

  @Test("Reasoning duration formatter formats seconds and minute-second spans")
  func reasoningDurationFormatterOutput() {
    #expect(MacReasoningDurationFormatter.format(seconds: 0) == "1s")
    #expect(MacReasoningDurationFormatter.format(seconds: 12) == "12s")
    #expect(MacReasoningDurationFormatter.format(seconds: 60) == "1m")
    #expect(MacReasoningDurationFormatter.format(seconds: 95) == "1m 35s")
  }
}
