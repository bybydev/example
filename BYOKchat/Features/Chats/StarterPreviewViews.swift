import AppFoundation
import BYOKchatProviderCore
import SwiftUI

struct StarterPreviewBadgePill: View {
  let text: String
  let isExhausted: Bool
  let action: () -> Void

  @Environment(\.appFoundationTheme) private var theme

  var body: some View {
    Button(action: action) {
      HStack(spacing: 6) {
        Image(systemName: "sparkles")
          .font(.system(size: 11, weight: .semibold))
          .foregroundStyle(isExhausted ? Color.orange : theme.accentColor)
        Text("Starter Preview · \(text)")
          .font(.system(size: 12.5, weight: .medium))
          .foregroundStyle(theme.primaryForegroundColor)
        Image(systemName: "info.circle")
          .font(.system(size: 11))
          .foregroundStyle(theme.secondaryForegroundColor)
      }
      .padding(.horizontal, 12)
      .padding(.vertical, 6)
      .background(theme.surfaceColor, in: Capsule())
      .overlay(
        Capsule()
          .strokeBorder(
            isExhausted ? Color.orange.opacity(0.4) : theme.borderColor,
            lineWidth: 0.75
          )
      )
    }
    .buttonStyle(.plain)
  }
}

struct StarterPreviewEmptyHero: View {
  let badgeText: String
  let isExhausted: Bool
  let onOpenInfo: () -> Void
  let onAddProvider: () -> Void

  @Environment(\.appFoundationTheme) private var theme

  var body: some View {
    VStack(spacing: 16) {
      StarterPreviewBadgePill(
        text: badgeText,
        isExhausted: isExhausted,
        action: onOpenInfo
      )

      Text("How can I help?")
        .font(.system(size: 30, weight: .semibold))
        .multilineTextAlignment(.center)

      Text("Try a few free preview messages now, or connect your own API key.")
        .font(.system(size: 15))
        .foregroundStyle(theme.secondaryForegroundColor)
        .multilineTextAlignment(.center)
        .frame(maxWidth: 320)

      Button(action: onAddProvider) {
        Label("Connect Provider", systemImage: "key.horizontal")
          .font(.system(size: 15, weight: .semibold))
          .padding(.horizontal, 18)
          .padding(.vertical, 8)
      }
      .buttonStyle(.borderedProminent)
      .buttonBorderShape(.capsule)
      .tint(theme.accentColor)
      .padding(.top, 4)
    }
    .frame(maxWidth: .infinity)
    .padding(.horizontal, 24)
  }
}

struct StarterPreviewHandoffCard: View {
  enum Kind {
    case exhausted
    case unavailable(String)
    case switchToConnectedProvider(accountLabel: String)

    var allowsModelChoice: Bool {
      if case .switchToConnectedProvider = self { return true }
      return false
    }
  }

  let kind: Kind
  let primaryAction: () -> Void
  var secondaryTitle: String = "Choose Model"
  var secondaryAction: (() -> Void)? = nil

  @Environment(\.appFoundationTheme) private var theme

  private var icon: String {
    switch kind {
    case .exhausted: "sparkles"
    case .unavailable: "exclamationmark.triangle"
    case .switchToConnectedProvider: "arrow.triangle.swap"
    }
  }

  private var title: String {
    switch kind {
    case .exhausted:
      "Starter Preview complete"
    case .unavailable:
      "BYOKCloud preview is temporarily unavailable"
    case .switchToConnectedProvider:
      "Continue with your provider"
    }
  }

  private var message: String {
    switch kind {
    case .exhausted:
      "You've used all free preview messages. Connect your own API key (free tiers on Gemini, Groq, OpenRouter) or a local server to keep chatting."
    case .unavailable(let text):
      text
    case .switchToConnectedProvider(let label):
      "This chat started in Starter Preview. Switch it to \(label) (or pick another model) to continue."
    }
  }

  private var buttonTitle: String {
    switch kind {
    case .exhausted, .unavailable:
      "Connect Provider"
    case .switchToConnectedProvider(let label):
      "Continue with \(label)"
    }
  }

  var body: some View {
    VStack(alignment: .leading, spacing: 12) {
      HStack(spacing: 8) {
        Image(systemName: icon)
          .font(.system(size: 15, weight: .semibold))
          .foregroundStyle(theme.accentColor)
        Text(title)
          .font(.system(size: 15, weight: .semibold))
          .foregroundStyle(theme.primaryForegroundColor)
      }

      Text(message)
        .font(.system(size: 13.5))
        .foregroundStyle(theme.secondaryForegroundColor)
        .fixedSize(horizontal: false, vertical: true)

      HStack(spacing: 10) {
        Button(action: primaryAction) {
          Text(buttonTitle)
            .font(.system(size: 14, weight: .semibold))
            .lineLimit(1)
            .frame(maxWidth: .infinity)
            .padding(.vertical, 6)
        }
        .buttonStyle(.borderedProminent)
        .tint(theme.accentColor)

        if let secondaryAction {
          Button(action: secondaryAction) {
            Text(secondaryTitle)
              .font(.system(size: 13.5, weight: .medium))
              .lineLimit(1)
          }
          .buttonStyle(.bordered)
          .tint(theme.accentColor)
          .fixedSize(horizontal: true, vertical: false)
        }
      }
    }
    .padding(14)
    .frame(maxWidth: .infinity, alignment: .leading)
    .background(theme.surfaceColor, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
    .overlay(
      RoundedRectangle(cornerRadius: 16, style: .continuous)
        .strokeBorder(theme.borderColor, lineWidth: 0.75)
    )
    .padding(.horizontal, 12)
    .padding(.vertical, 6)
  }
}

struct StarterPreviewInfoSheet: View {
  let availability: StarterPreviewAvailability
  let onAddProvider: () -> Void

  @Environment(\.dismiss) private var dismiss
  @Environment(\.appFoundationTheme) private var theme

  var body: some View {
    NavigationStack {
      List {
        Section {
          VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 8) {
              Image(systemName: "sparkles")
                .foregroundStyle(theme.accentColor)
              Text("\(StarterPreviewTarget.providerDisplayName) · \(StarterPreviewTarget.modelDisplayName)")
                .font(.headline)
              Spacer()
              Text(availability.badgeText)
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(availability.isExhausted ? Color.orange : theme.accentColor)
            }
            Text(
              "Starter Preview is for preview purposes only and includes just a small number of free messages so you can try BYOK Chat before adding an API key."
            )
            .font(.subheadline)
            .foregroundStyle(theme.secondaryForegroundColor)

            HStack(alignment: .top, spacing: 8) {
              Image(systemName: "exclamationmark.triangle.fill")
                .font(.caption.weight(.semibold))
                .foregroundStyle(.orange)
                .padding(.top, 2)
              Text(
                "For everyday use, connect your own API key or local server. Starter Preview quota is strictly limited and may change."
              )
              .font(.caption)
              .foregroundStyle(theme.secondaryForegroundColor)
              .fixedSize(horizontal: false, vertical: true)
            }
            .padding(10)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(Color.orange.opacity(0.10), in: RoundedRectangle(cornerRadius: 10, style: .continuous))
          }
          .padding(.vertical, 4)
        }
        .listRowBackground(theme.surfaceColor)

        Section("Good to know") {
          Label("Text-only preview (no image/file attachments or MCP tools)", systemImage: "text.bubble")
          Label(
            "Routed through BYOKCloud without storing prompts",
            systemImage: "lock.shield"
          )
          Label(
            "Your own API keys always connect directly from your device",
            systemImage: "key.horizontal"
          )
        }
        .font(.subheadline)
        .foregroundStyle(theme.primaryForegroundColor)
        .listRowBackground(theme.surfaceColor)

        Section {
          Button {
            dismiss()
            onAddProvider()
          } label: {
            Label("Connect Your Own Provider", systemImage: "plus.circle.fill")
              .font(.headline)
              .frame(maxWidth: .infinity, alignment: .center)
          }
          .tint(theme.accentColor)
        }
        .listRowBackground(theme.surfaceColor)
      }
      .scrollContentBackground(.hidden)
      .background(AppThemeBackground(theme: theme))
      .navigationTitle(StarterPreviewTarget.providerDisplayName)
      .navigationBarTitleDisplayMode(.inline)
      .toolbar {
        ToolbarItem(placement: .confirmationAction) {
          Button("Done") { dismiss() }
        }
      }
    }
  }
}
