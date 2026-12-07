import SwiftUI

/// Plan's calendar header (Plan redesign slice 1, owner 2026-12-07): one line, "‹ 30 Nov – 6 Dec ›" with a plain
/// "Month" text button on the right (or "‹ December 2026 ›" and "Week"). It replaced the Week / Month switch and the
/// "‹ This week ›" row; Today shows beside it once you've stepped away. Its ⋯ (Clear past plans) went (owner
/// 2026-12-07): Plan tidies uncooked past plans on open (`tidyPastPlans`).
struct PlanWeekBar: View {
    @Binding var mode: PlanWeek.Mode
    /// "30 Nov – 6 Dec", "December 2026".
    let title: String
    /// "This week, 30 Nov – 6 Dec" for VoiceOver.
    let spokenTitle: String
    /// Showing this week (or this month): Today has nowhere to go, so it hides.
    let isCurrent: Bool
    let canGoBack: Bool
    let canGoForward: Bool
    let onStep: (Int) -> Void
    let onToday: () -> Void

    var body: some View {
        // One line where it fits; at large text sizes or long date formats ("30. Nov. – 6. Dez.") the links drop to a
        // second line rather than squeezing the dates to "…".
        ViewThatFits(in: .horizontal) {
            HStack(spacing: AppTheme.spacing4) {
                stepper
                Spacer(minLength: AppTheme.spacing8)
                links
            }
            VStack(alignment: .leading, spacing: 0) {
                stepper
                HStack(spacing: AppTheme.spacing16) {
                    links
                    Spacer(minLength: 0)
                }
            }
        }
        .padding(.horizontal, AppTheme.spacing4)
    }

    private var stepper: some View {
        HStack(spacing: AppTheme.spacing4) {
            stepButton(-1, systemImage: "chevron.left", label: mode == .week ? "Previous week" : "Previous month",
                       id: "plan.previous", enabled: canGoBack)
            Text(title)
                .font(.headline)
                .adaptiveForegroundColor()
                .lineLimit(1)
                .minimumScaleFactor(0.8)
                .accessibilityLabel(spokenTitle)
                .accessibilityAddTraits(.isHeader)
                .accessibilityIdentifier("plan.title")
            stepButton(1, systemImage: "chevron.right", label: mode == .week ? "Next week" : "Next month",
                       id: "plan.next", enabled: canGoForward)
        }
    }

    @ViewBuilder
    private var links: some View {
        if !isCurrent {
            PlanTextLink("Today", systemImage: "arrow.uturn.backward", leading: true, id: "plan.today",
                         action: onToday)
        }
        modeButton
    }

    /// Plain text naming the other view, ≥ 44 pt tall (Screen rule 2) — a quiet link, not a second primary.
    private var modeButton: some View {
        Button {
            HapticManager.shared.light()
            mode = mode.other
        } label: {
            Text(mode.other.rawValue)
                .font(.subheadline.weight(.semibold))
                .adaptiveForegroundColor()
                .fixedSize()
                .frame(minWidth: AppTheme.height44, minHeight: AppTheme.height44)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityHint(mode == .week ? "Shows the whole month" : "Shows one week")
        .accessibilityIdentifier("plan.mode")
    }

    private func stepButton(_ step: Int, systemImage: String, label: String, id: String, enabled: Bool) -> some View {
        Button {
            HapticManager.shared.light()
            onStep(step)
        } label: {
            Image(systemName: systemImage)
                .font(.body.weight(.semibold))
                .adaptiveForegroundColor()
                .frame(width: AppTheme.height44, height: AppTheme.height44)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .disabled(!enabled)
        .opacity(enabled ? 1 : AppTheme.lowEmphasisOpacity)
        .accessibilityLabel(label)
        .accessibilityIdentifier(id)
    }
}

/// Plain text with a chevron or arrow, ≥ 44 pt tall (Screen rule 2) — a quiet link, not a button shape.
struct PlanTextLink: View {
    let title: String
    let systemImage: String
    let leading: Bool
    let id: String
    let action: () -> Void

    init(_ title: String, systemImage: String, leading: Bool, id: String, action: @escaping () -> Void) {
        self.title = title
        self.systemImage = systemImage
        self.leading = leading
        self.id = id
        self.action = action
    }

    var body: some View {
        Button {
            HapticManager.shared.light()
            action()
        } label: {
            Text(leading ? "\(Image(systemName: systemImage)) \(title)" : "\(title) \(Image(systemName: systemImage))")
                .font(.subheadline.weight(.semibold))
                .adaptiveForegroundColor()
                .fixedSize()
                .frame(minHeight: AppTheme.height44)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(title)
        .accessibilityIdentifier(id)
    }
}
