import AppFoundation
import SwiftUI

struct NotificationsSettingsView: View {
  @Bindable var preferences: AppPreferencesModel
  @Bindable var notifications: LocalNotificationCoordinator

  @Environment(\.appFoundationTheme) private var theme
  @Environment(\.scenePhase) private var scenePhase
  @State private var isUpdatingPermission = false

  var body: some View {
    Form {
      Section {
        Toggle(
          "Allow Notifications",
          isOn: Binding(
            get: { notifications.isEffectivelyEnabled },
            set: { enabled in
              guard !isUpdatingPermission else { return }
              isUpdatingPermission = true
              Task { @MainActor in
                defer { isUpdatingPermission = false }
                await notifications.setNotificationsEnabled(enabled)
              }
            }
          )
        )
        .disabled(isUpdatingPermission)

        if notifications.isDenied {
          Label(
            "Notifications are off in iOS Settings.",
            systemImage: "exclamationmark.triangle.fill"
          )
          .font(.footnote)
          .foregroundStyle(Color.orange)

          Button("Open iOS Settings") {
            notifications.openSystemNotificationSettings()
          }
        }
      } footer: {
        Text(
          "Notify you when a reply finishes, fails, or needs approval while BYOK Chat is in the background."
        )
        .foregroundStyle(theme.secondaryForegroundColor)
      }
      .listRowBackground(theme.surfaceColor)

      if notifications.isEffectivelyEnabled {
        Section("Notify When") {
          Toggle("Response Ready", isOn: $preferences.notifyOnTurnCompleted)
          Toggle("Tool Approval or Input Needed", isOn: $preferences.notifyOnActionRequired)
          Toggle("Response Failed", isOn: $preferences.notifyOnTurnFailed)
        }
        .listRowBackground(theme.surfaceColor)

        Section("Style") {
          Toggle("Sound", isOn: $preferences.notificationSoundEnabled)
        }
        .listRowBackground(theme.surfaceColor)
      }
    }
    .scrollContentBackground(.hidden)
    .foregroundStyle(theme.primaryForegroundColor)
    .background(AppThemeBackground(theme: theme))
    .navigationTitle("Notifications")
    .navigationBarTitleDisplayMode(.inline)
    .task {
      await notifications.refreshAuthorizationStatus()
    }
    .onChange(of: scenePhase) { _, phase in
      if phase == .active {
        Task { await notifications.refreshAuthorizationStatus() }
      }
    }
  }
}
