#if canImport(AppKit)
import AppKit
import BYOKChatRendererCore
import SwiftUI

/// Thin `NSViewControllerRepresentable` bridge embedding `TranscriptTableViewController`
/// inside macOS `MacChatPaneView` behind `#if DEBUG`.
public struct NativeTranscriptAppKitView: NSViewControllerRepresentable {
  public let messages: [TranscriptInputMessage]
  public let interactiveCards: [TranscriptInteractiveCardDescriptor]
  public let interactiveCardViewBuilder: (@MainActor (String) -> AnyView?)?
  public let theme: TranscriptTheme
  public let layoutEngine: TranscriptLayoutEngine
  public let bottomInset: CGFloat
  public let maxContentWidth: CGFloat
  public let isActive: Bool
  public let scrollToBottomToken: Int
  public let scrollToBottomAnimated: Bool
  public let searchState: TranscriptSearchState
  public let scrollTarget: TranscriptScrollTarget?
  public let interaction: TranscriptInteraction
  public let onScrollStateChange: (_ isNearBottom: Bool, _ userDidScroll: Bool) -> Void
  public let onInitialLayoutReady: () -> Void

  public init(
    messages: [TranscriptInputMessage],
    interactiveCards: [TranscriptInteractiveCardDescriptor] = [],
    interactiveCardViewBuilder: (@MainActor (String) -> AnyView?)? = nil,
    theme: TranscriptTheme,
    layoutEngine: TranscriptLayoutEngine,
    bottomInset: CGFloat = 120,
    maxContentWidth: CGFloat = 740,
    isActive: Bool = true,
    scrollToBottomToken: Int = 0,
    scrollToBottomAnimated: Bool = true,
    searchState: TranscriptSearchState = .empty,
    scrollTarget: TranscriptScrollTarget? = nil,
    interaction: TranscriptInteraction = .none,
    onScrollStateChange: @escaping (_ isNearBottom: Bool, _ userDidScroll: Bool) -> Void = { _, _ in },
    onInitialLayoutReady: @escaping () -> Void = {}
  ) {
    self.messages = messages
    self.interactiveCards = interactiveCards
    self.interactiveCardViewBuilder = interactiveCardViewBuilder
    self.theme = theme
    self.layoutEngine = layoutEngine
    self.bottomInset = bottomInset
    self.maxContentWidth = maxContentWidth
    self.isActive = isActive
    self.scrollToBottomToken = scrollToBottomToken
    self.scrollToBottomAnimated = scrollToBottomAnimated
    self.searchState = searchState
    self.scrollTarget = scrollTarget
    self.interaction = interaction
    self.onScrollStateChange = onScrollStateChange
    self.onInitialLayoutReady = onInitialLayoutReady
  }

  public func makeCoordinator() -> Coordinator {
    Coordinator()
  }

  public func makeNSViewController(context: Context) -> TranscriptTableViewController {
    let controller = TranscriptTableViewController(layoutEngine: layoutEngine)
    controller.onScrollStateChange = onScrollStateChange
    controller.onInitialLayoutReady = onInitialLayoutReady
    return controller
  }

  public func updateNSViewController(
    _ controller: TranscriptTableViewController,
    context: Context
  ) {
    controller.onScrollStateChange = onScrollStateChange
    controller.onInitialLayoutReady = onInitialLayoutReady
    controller.update(
      messages: messages,
      interactiveCards: interactiveCards,
      interactiveCardViewBuilder: interactiveCardViewBuilder,
      theme: theme,
      bottomInset: bottomInset,
      maxContentWidth: maxContentWidth,
      isActive: isActive,
      searchState: searchState,
      scrollTarget: scrollTarget,
      interaction: interaction
    )
    if scrollToBottomToken != context.coordinator.lastScrollToBottomToken {
      context.coordinator.lastScrollToBottomToken = scrollToBottomToken
      if scrollToBottomToken > 0 {
        controller.scrollToBottom(animated: scrollToBottomAnimated)
      }
    }
  }

  @MainActor
  public final class Coordinator {
    var lastScrollToBottomToken: Int = 0
  }
}
#endif
