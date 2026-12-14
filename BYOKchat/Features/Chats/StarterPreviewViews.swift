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
