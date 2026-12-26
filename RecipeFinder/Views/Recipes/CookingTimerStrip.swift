import SwiftUI

/// Every running cooking timer as a row of pills ("Rice 12:00") above the step, on every step, so a timer started
/// earlier stays in sight. Tap a pill for Pause / +1 min / Stop.
struct CookingTimerStrip: View {
    @Environment(\.cookingTimers) private var cookingTimers
    /// Settings → Timer alerts; switched off there, no alert is expected, so the off note stays away.
    @AppStorage(PreferenceKey.timerNotifications.rawValue) private var timerAlerts = true

    var body: some View {
        if !cookingTimers.timers.isEmpty {
            TimelineView(.periodic(from: .now, by: 1)) { context in
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: AppTheme.spacing8) {
                        ForEach(cookingTimers.timers) { timer in
                            pill(timer, now: context.date)
                        }
                    }
                }
                .onChange(of: CookingTimerBoard.doneIDs(cookingTimers.timers, at: context.date)) { old, new in
                    // In-app signal too: the notification may be off or not allowed.
                    if !new.subtracting(old).isEmpty { HapticManager.shared.celebrate() }
                }
            }
            .notificationsOffNote(.timer, above: true, spacing: AppTheme.spacing8, isActive: timerAlerts)
            .padding(.bottom, AppTheme.spacing8)
            .transition(.opacity)
        }
    }

    private func pill(_ timer: CookingTimerBoard.Timer, now: Date) -> some View {
        CookingTimerMenu(timer: timer, now: now) { left in
            HStack(spacing: AppTheme.spacing6) {
                Image(systemName: CookingTimerMenu<EmptyView>.icon(timer, left: left))
                    .foregroundStyle(left == 0 ? AnyShapeStyle(Color.green) : AnyShapeStyle(HierarchicalShapeStyle.primary))
                Text(timer.name)
                    .lineLimit(1)
                Text(left == 0 ? "Done" : DurationFormatter.clock(seconds: left))
                    .monospacedDigit()
            }
            .font(.subheadline.weight(.semibold))
            .adaptiveForegroundColor()
            .padding(.horizontal, AppTheme.spacing12)
            .padding(.vertical, AppTheme.spacing8)
            .appCard(in: Capsule())
            // The pill keeps its height; the 44 pt target (SHIP_BAR F8) reaches past it, above and below.
            .frame(minHeight: AppTheme.height44)
        }
        .accessibilityIdentifier("cooking.timer")
    }

    static func accessibilityLabel(name: String, left: Int, paused: Bool) -> String {
        if left == 0 { return "\(name) timer, done" }
        return "\(name) timer, \(CookingTimerBoard.spoken(seconds: left)) left\(paused ? ", paused" : "")"
    }
}

/// One timer's actions — Pause / Resume, +1 min, Stop (Clear once done) — shared by cooking mode's pills and the
/// recipe page's timer row, so both offer the same things.
struct CookingTimerMenu<Content: View>: View {
    let timer: CookingTimerBoard.Timer
    let now: Date
    /// The visible control, given the seconds left.
    @ViewBuilder let content: (Int) -> Content

    var body: some View {
        let left = timer.remaining(at: now)
        let done = left == 0
        // The control redraws every second. The menu lies over it instead of holding it as its label, because a menu
        // rebuilt while open drops the tap that lands during the rebuild.
        content(left)
            .accessibilityHidden(true)
            .overlay {
                CookingTimerActions(timer: timer, done: done)
                    .equatable()
                    .accessibilityLabel(CookingTimerStrip.accessibilityLabel(name: timer.name, left: left, paused: timer.isPaused))
                    .accessibilityHint(Self.hint(done: done))
            }
    }

    static func hint(done: Bool) -> String {
        done ? "Add a minute or clear" : "Pause, add a minute or stop"
    }

    static func icon(_ timer: CookingTimerBoard.Timer, left: Int) -> String {
        left == 0 ? "bell.fill" : (timer.isPaused ? "pause.fill" : "timer")
    }
}

/// The menu itself, clear and as large as the control under it. Equatable, so a tick that changes neither the timer nor
/// whether it's done leaves an open menu alone.
private struct CookingTimerActions: View, Equatable {
    let timer: CookingTimerBoard.Timer
    let done: Bool
    @Environment(\.cookingTimers) private var cookingTimers

    nonisolated static func == (lhs: Self, rhs: Self) -> Bool {
        lhs.timer == rhs.timer && lhs.done == rhs.done
    }

    var body: some View {
        Menu {
            if !done {
                Button { cookingTimers.togglePause(timer.id) } label: {
                    Label(timer.isPaused ? "Resume" : "Pause", systemImage: timer.isPaused ? "play.fill" : "pause.fill")
                }
            }
            Button { cookingTimers.addMinute(timer.id) } label: {
                Label("Add 1 minute", systemImage: "plus")
            }
            Button(role: .destructive) { withAnimation(.appSnappy) { cookingTimers.stop(timer.id) } } label: {
                Label(done ? "Clear" : "Stop", systemImage: done ? "checkmark" : "stop.fill")
            }
        } label: {
            Color.clear
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .contentShape(Rectangle())
        }
    }
}
