import BYOKchatProviderCore
import Observation

/// Lightweight live streaming state for an active assistant turn on macOS so
/// `MacChatSessionModel.displayMessage(_:)` reflects coalesced token deltas
/// immediately without re-persisting on every chunk.
@MainActor
@Observable
final class MacLiveMessagePresentation {
  let messageID: ChatMessageID
  private(set) var content = ""
  private(set) var reasoning = ""
  private(set) var usage: ProviderUsage?
  private(set) var webSearches: [ChatWebSearchActivity] = []

  init(messageID: ChatMessageID) {
    self.messageID = messageID
  }

  @discardableResult
  func apply(
    content: String,
    reasoning: String,
    usage: ProviderUsage?,
    webSearches: [ChatWebSearchActivity] = [],
    complete: Bool = false
  ) -> Bool {
    let contentChanged = self.content != content || complete
    let reasoningChanged = self.reasoning != reasoning || complete
    let usageChanged = self.usage != usage
    let webSearchesChanged = self.webSearches != webSearches

    guard contentChanged || reasoningChanged || usageChanged || webSearchesChanged else {
      return false
    }

    self.content = content
    self.reasoning = reasoning
    self.usage = usage
    self.webSearches = webSearches
    return true
  }

  func resolve(_ stored: ChatMessage) -> ChatMessage {
    var result = stored
    result.content = content
    result.reasoning = reasoning
    result.usage = usage ?? stored.usage
    if !webSearches.isEmpty {
      result.webSearches = webSearches
    }
    result.status = .streaming
    return result
  }

  func cancelPendingRenders() {}
}
