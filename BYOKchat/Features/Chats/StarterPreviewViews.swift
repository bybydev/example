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
  let onSelectPrompt: (String) -> Void
  let onOpenInfo: () -> Void
  let onAddProvider: () -> Void

  @Environment(\.appFoundationTheme) private var theme

  var body: some View {
    VStack(spacing: 18) {
      StarterPreviewBadgePill(
        text: badgeText,
        isExhausted: isExhausted,
        action: onOpenInfo
      )

      Text("How can I help?")
        .font(.system(size: 30, weight: .semibold))
        .multilineTextAlignment(.center)

      Text(
        "Try BYOK Chat right away with free Starter Preview messages. Connect your own API key anytime for unlimited models, images, and tools."
      )
      .font(.system(size: 14))
      .foregroundStyle(theme.secondaryForegroundColor)
      .multilineTextAlignment(.center)
      .frame(maxWidth: 420)

      if !isExhausted {
        VStack(spacing: 10) {
          ForEach(StarterPreviewPromptSuggestion.defaults) { suggestion in
            Button {
              onSelectPrompt(suggestion.prompt)
            } label: {
              HStack(spacing: 12) {
                Image(systemName: suggestion.systemImage)
                  .font(.system(size: 14, weight: .semibold))
                  .foregroundStyle(theme.accentColor)
                  .frame(width: 28, height: 28)
                  .background(theme.accentColor.opacity(0.12), in: RoundedRectangle(cornerRadius: 8))
                VStack(alignment: .leading, spacing: 2) {
                  Text(suggestion.title)
                    .font(.system(size: 14, weight: .semibold))
                    .foregroundStyle(theme.primaryForegroundColor)
                  Text(suggestion.subtitle)
                    .font(.system(size: 12))
                    .foregroundStyle(theme.secondaryForegroundColor)
                }
                Spacer(minLength: 8)
                Image(systemName: "arrow.up.right")
                  .font(.system(size: 12, weight: .semibold))
                  .foregroundStyle(theme.secondaryForegroundColor.opacity(0.75))
              }
              .padding(.horizontal, 14)
              .padding(.vertical, 10)
              .background(theme.surfaceColor, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
              .overlay(
                RoundedRectangle(cornerRadius: 14, style: .continuous)
                  .strokeBorder(theme.borderColor, lineWidth: 0.75)
              )
            }
            .buttonStyle(.plain)
          }
        }
        .frame(maxWidth: 420)
      }

      Button {
        onAddProvider()
      } label: {
        Label("Already have an API key? Connect Provider", systemImage: "key.horizontal")
          .font(.system(size: 13.5, weight: .medium))
      }
      .buttonStyle(.borderless)
      .tint(theme.accentColor)
    }
    .frame(maxWidth: .infinity)
    .padding(.horizontal, 16)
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
      "Starter Preview unavailable"
    case .switchToConnectedProvider:
      "Continue with your provider"
    }
  }

  private var message: String {
    switch kind {
    case .exhausted:
      "You've used all 10 free Starter Preview messages. Connect your own API key (free tiers available on Gemini, Groq, and OpenRouter) or a local Ollama / LM Studio server to keep chatting."
    case .unavailable(let text):
      text
    case .switchToConnectedProvider(let label):
      "This chat started in Starter Preview. Switch it to \(label) (or pick another model) to continue."
    }
  }

  private var buttonTitle: String {
    switch kind {
    case .exhausted, .unavailable:
      "Add Provider Connection"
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
            .frame(maxWidth: .infinity)
            .padding(.vertical, 6)
        }
        .buttonStyle(.borderedProminent)
        .tint(theme.accentColor)

        if let secondaryAction {
          Button("Choose Model", action: secondaryAction)
            .font(.system(size: 13.5, weight: .medium))
            .buttonStyle(.bordered)
            .tint(theme.accentColor)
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
              Text("Starter Preview")
                .font(.headline)
              Spacer()
              Text(availability.badgeText)
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(availability.isExhausted ? Color.orange : theme.accentColor)
            }
            Text(
              "Includes up to \(availability.limitMessages) lifetime free messages so you can try BYOK Chat before setting up an API key."
            )
            .font(.subheadline)
            .foregroundStyle(theme.secondaryForegroundColor)
          }
          .padding(.vertical, 4)
        }
        .listRowBackground(theme.surfaceColor)

        Section("Good to know") {
          Label("Text-only preview (no image/file attachments or MCP tools)", systemImage: "text.bubble")
          Label(
            "Routed through BYOK Chat’s preview relay without storing prompts",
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
      .navigationTitle("Starter Preview")
      .navigationBarTitleDisplayMode(.inline)
      .toolbar {
        ToolbarItem(placement: .confirmationAction) {
          Button("Done") { dismiss() }
        }
      }
    }
  }
}
