import SwiftUI
import UserNotifications

/// "Notifications are off" with an Open Settings button, shown where the cook sets a reminder while iOS blocks
/// notifications, so a reminder never fails silently (rule 10, visible status; owner #34). Shows nothing otherwise,
/// and re-reads iOS's answer on coming back from Settings.
struct NotificationsOffNote: View {
    /// Which reminder won't arrive; picks the line under the title.
    enum Reminder {
        case meal
        case useBy
        case timer

        var message: String {
            switch self {
            case .meal: "Turn them on in Settings to get this reminder."
            case .useBy: "Turn them on in Settings for a reminder the evening before."
            case .timer: "Turn them on in Settings to hear when a timer finishes."
            }
        }
    }

    static let title = "Notifications are off"

    let reminder: Reminder

    @Environment(\.scenePhase) private var scenePhase
    @State private var status: UNAuthorizationStatus = .notDetermined

    /// Only a definite no: before the first ask iOS still prompts when the reminder is saved.
    static func isShown(_ status: UNAuthorizationStatus) -> Bool {
        status == .denied
    }

    var body: some View {
        // A VStack, not a Group: it stays in the tree while empty, so `.task` still reads the status.
        VStack(spacing: 0) {
            if Self.isShown(status) { note }
        }
        .task { await refresh() }
        .onChange(of: scenePhase) { _, phase in
            if phase == .active { Task { await refresh() } }
        }
    }

    private var note: some View {
        HStack(alignment: .top, spacing: AppTheme.spacing12) {
            Image(systemName: "bell.slash.fill")
                .foregroundStyle(AppTheme.accentColor)
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: AppTheme.spacing4) {
                Text(Self.title)
                    .font(.subheadline.weight(.semibold))
                    .adaptiveForegroundColor()
                Text(reminder.message)
                    .font(.footnote)
                    .adaptiveSecondaryForeground()
                    .fixedSize(horizontal: false, vertical: true)
                Button("Open Settings", action: openSystemSettings)
                    .font(.footnote.weight(.semibold))
                    .foregroundStyle(AppTheme.accentColor)
                    .frame(minHeight: 44)
                    .contentShape(Rectangle())
                    .accessibilityIdentifier("notificationsOff.openSettings")
            }
        }
        .padding(AppTheme.spacing12)
        .frame(maxWidth: .infinity, alignment: .leading)
        .appCard()
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("notificationsOff.note")
    }

    private func refresh() async {
        status = await NotificationManager.shared.authorizationStatus()
    }

    private func openSystemSettings() {
        if let url = URL(string: UIApplication.openSettingsURLString) {
            UIApplication.shared.open(url)
        }
    }
}
