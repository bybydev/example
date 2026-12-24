#if canImport(UIKit)
import BYOKChatRendererCore
import SwiftUI
import UIKit

/// Thin `UIViewControllerRepresentable` bridge embedding `TranscriptCollectionViewController`
/// inside iOS `ChatView` behind `#if DEBUG`.
public struct NativeTranscriptUIKitView: UIViewControllerRepresentable {
  public let messages: [TranscriptInputMessage]
  public let interactiveCards: [TranscriptInteractiveCardDescriptor]
  public let interactiveCardViewBuilder: (@MainActor (String) -> AnyView?)?
  public let theme: TranscriptTheme
  public let layoutEngine: TranscriptLayoutEngine
  public let topSafeAreaInset: CGFloat
  public let bottomSafeAreaInset: CGFloat
  public let bottomInset: CGFloat
  public let scrollToBottomToken: Int
  public let scrollToBottomAnimated: Bool
  public let searchState: TranscriptSearchState
  public let scrollTarget: TranscriptScrollTarget?
  public let interaction: TranscriptInteraction
  public let onScrollStateChange: (_ isNearBottom: Bool, _ isUserDragging: Bool) -> Void
  public let onInitialLayoutReady: () -> Void
  public let onTapBackground: () -> Void

  public init(
    messages: [TranscriptInputMessage],
    interactiveCards: [TranscriptInteractiveCardDescriptor] = [],
    interactiveCardViewBuilder: (@MainActor (String) -> AnyView?)? = nil,
    theme: TranscriptTheme,
    layoutEngine: TranscriptLayoutEngine,
    topSafeAreaInset: CGFloat = 0,
    bottomSafeAreaInset: CGFloat = 0,
    bottomInset: CGFloat = 0,
    scrollToBottomToken: Int = 0,
    scrollToBottomAnimated: Bool = true,
    searchState: TranscriptSearchState = .empty,
    scrollTarget: TranscriptScrollTarget? = nil,
    interaction: TranscriptInteraction = .none,
    onScrollStateChange: @escaping (_ isNearBottom: Bool, _ isUserDragging: Bool) -> Void = { _, _ in },
    onInitialLayoutReady: @escaping () -> Void = {},
    onTapBackground: @escaping () -> Void = {}
  ) {
    self.messages = messages
    self.interactiveCards = interactiveCards
    self.interactiveCardViewBuilder = interactiveCardViewBuilder
    self.theme = theme
    self.layoutEngine = layoutEngine
    self.topSafeAreaInset = topSafeAreaInset
    self.bottomSafeAreaInset = bottomSafeAreaInset
    self.bottomInset = bottomInset
    self.scrollToBottomToken = scrollToBottomToken
    self.scrollToBottomAnimated = scrollToBottomAnimated
    self.searchState = searchState
    self.scrollTarget = scrollTarget
    self.interaction = interaction
    self.onScrollStateChange = onScrollStateChange
    self.onInitialLayoutReady = onInitialLayoutReady
    self.onTapBackground = onTapBackground
  }

  public func makeCoordinator() -> Coordinator {
    Coordinator()
  }

  public func makeUIViewController(context: Context) -> TranscriptCollectionViewController {
    let controller = TranscriptCollectionViewController(layoutEngine: layoutEngine)
    controller.onScrollStateChange = onScrollStateChange
    controller.onInitialLayoutReady = onInitialLayoutReady
    controller.onTapBackground = onTapBackground
    return controller
  }

  public func updateUIViewController(
    _ controller: TranscriptCollectionViewController,
    context: Context
  ) {
    controller.onScrollStateChange = onScrollStateChange
    controller.onInitialLayoutReady = onInitialLayoutReady
    controller.onTapBackground = onTapBackground
    controller.update(
      messages: messages,
      interactiveCards: interactiveCards,
      interactiveCardViewBuilder: interactiveCardViewBuilder,
      theme: theme,
      topSafeAreaInset: topSafeAreaInset,
      bottomSafeAreaInset: bottomSafeAreaInset,
      bottomInset: bottomInset,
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
