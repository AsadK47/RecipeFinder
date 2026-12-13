import SwiftUI
import UserNotifications

/// "Notifications are off" with an Open Settings button, shown where the cook sets a reminder while iOS blocks
/// notifications, so a reminder never fails silently (rule 10, visible status; owner #34). Attach it to the control
/// that sets the reminder with `.notificationsOffNote(_:)`: it adds nothing (no view, no spacing) unless iOS has said
/// no, and re-reads iOS's answer on coming back from Settings.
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
            case .timer: "Turn them on in Settings to know when a timer finishes."
            }
        }
    }

    static let title = "Notifications are off"

    /// Only a definite no: before the first ask iOS still prompts when the reminder is saved.
    static func isShown(_ status: UNAuthorizationStatus) -> Bool {
        status == .denied
    }

    let reminder: Reminder

    var body: some View {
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

    private func openSystemSettings() {
        if let url = URL(string: UIApplication.openSettingsURLString) {
            UIApplication.shared.open(url)
        }
    }
}

/// Reads iOS's answer and stacks the note above or below the control, with `spacing` only while it shows.
private struct NotificationsOffNoteModifier: ViewModifier {
    let reminder: NotificationsOffNote.Reminder
    let above: Bool
    let spacing: CGFloat

    @Environment(\.scenePhase) private var scenePhase
    @State private var status: UNAuthorizationStatus = .notDetermined

    func body(content: Content) -> some View {
        let shown = NotificationsOffNote.isShown(status)
        VStack(spacing: spacing) {
            if shown && above { NotificationsOffNote(reminder: reminder) }
            content
            if shown && !above { NotificationsOffNote(reminder: reminder) }
        }
        .task { await refresh() }
        .onChange(of: scenePhase) { _, phase in
            if phase == .active { Task { await refresh() } }
        }
    }

    private func refresh() async {
        status = await NotificationManager.shared.authorizationStatus()
    }
}

extension View {
    /// Adds "Notifications are off" next to this reminder control while iOS blocks notifications; `isActive: false`
    /// (the cook switched these alerts off in the app) adds nothing.
    @ViewBuilder
    func notificationsOffNote(
        _ reminder: NotificationsOffNote.Reminder,
        above: Bool = false,
        spacing: CGFloat = AppTheme.spacing16,
        isActive: Bool = true
    ) -> some View {
        if isActive {
            modifier(NotificationsOffNoteModifier(reminder: reminder, above: above, spacing: spacing))
        } else {
            self
        }
    }
}
