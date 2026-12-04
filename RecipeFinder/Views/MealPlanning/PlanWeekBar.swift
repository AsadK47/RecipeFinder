import SwiftUI

/// Plan's calendar controls (vision reset 2026-11-29): the Week / Month switch, then "‹ This week ›" with Today to jump
/// back once you've stepped away. Replaced the rolling week's "Next week ›" / "This week" links. The ⋯ (Clear past
/// plans) ends the Week / Month row, off the title row (owner 2026-12-03).
struct PlanWeekBar: View {
    @Binding var mode: PlanWeek.Mode
    /// "This week", "Next week", "7 – 13 Dec", "December 2026".
    let title: String
    /// Showing this week (or this month): Today has nowhere to go, so it hides.
    let isCurrent: Bool
    let canGoBack: Bool
    let canGoForward: Bool
    let onStep: (Int) -> Void
    let onToday: () -> Void
    let onClearPastPlans: () -> Void

    var body: some View {
        VStack(spacing: AppTheme.spacing8) {
            HStack(spacing: AppTheme.spacing8) {
                Picker("Show", selection: $mode) {
                    ForEach(PlanWeek.Mode.allCases) { Text($0.rawValue).tag($0) }
                }
                .pickerStyle(.segmented)
                .accessibilityIdentifier("plan.mode")
                CircleMenuButton(accessibilityLabel: "More options") {
                    Button(role: .destructive, action: onClearPastPlans) {
                        Label("Clear past plans", systemImage: "trash")
                    }
                }
                .accessibilityIdentifier("plan.more")
            }

            HStack(spacing: AppTheme.spacing4) {
                stepButton(-1, systemImage: "chevron.left", label: mode == .week ? "Previous week" : "Previous month",
                           id: "plan.previous", enabled: canGoBack)
                Text(title)
                    .font(.headline)
                    .adaptiveForegroundColor()
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)
                    .accessibilityAddTraits(.isHeader)
                    .accessibilityIdentifier("plan.title")
                stepButton(1, systemImage: "chevron.right", label: mode == .week ? "Next week" : "Next month",
                           id: "plan.next", enabled: canGoForward)
                Spacer(minLength: AppTheme.spacing8)
                if !isCurrent {
                    PlanTextLink("Today", systemImage: "arrow.uturn.backward", leading: true, id: "plan.today",
                                 action: onToday)
                }
            }
        }
        .padding(.horizontal, AppTheme.spacing4)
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
