import SwiftUI

extension View {
    /// Runs `action` when the app comes back to the front, and when the day changes while it's open (or the clock or time
    /// zone changes it), so a screen that says "tonight" or "in 3 days" doesn't keep yesterday's answer. Not on first appearing.
    func onReturnOrNewDay(center: NotificationCenter = .default, perform action: @escaping @MainActor () -> Void) -> some View {
        modifier(ReturnOrNewDay(center: center, action: action))
    }
}

private struct ReturnOrNewDay: ViewModifier {
    let center: NotificationCenter
    let action: @MainActor () -> Void
    @Environment(\.scenePhase) private var scenePhase

    func body(content: Content) -> some View {
        content
            .onChange(of: scenePhase) { _, phase in
                if phase == .active { action() }
            }
            .task {
                for await _ in center.notifications(named: .NSCalendarDayChanged).map({ _ in () }) {
                    action()
                }
            }
    }
}
