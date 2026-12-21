import AppFoundation
import SwiftUI

struct WebAccessSettingsView: View {
  @Bindable var preferences: AppPreferencesModel

  @Environment(\.appFoundationTheme) private var theme

  var body: some View {
    Form {
      Section {
        Toggle("Web Search", isOn: $preferences.webSearchEnabled)
      } header: {
        Text("Web Search")
      } footer: {
        Text(
          "Let supported models search the web when needed across all chats. Provider search fees may apply."
        )
        .foregroundStyle(theme.secondaryForegroundColor)
      }
      .listRowBackground(theme.surfaceColor)

      Section {
        Toggle("Web Fetch", isOn: $preferences.webFetchEnabled)
      } header: {
        Text("Web Fetch")
      } footer: {
        Text(
          "Allow tool-capable models to read public webpages you link or reference across all chats. Runs locally with no search fee."
        )
        .foregroundStyle(theme.secondaryForegroundColor)
      }
      .listRowBackground(theme.surfaceColor)
    }
    .scrollContentBackground(.hidden)
    .foregroundStyle(theme.primaryForegroundColor)
    .background(AppThemeBackground(theme: theme))
    .navigationTitle("Web Access")
    .navigationBarTitleDisplayMode(.inline)
  }
}
