import SwiftUI

/// Which seven nights Plan shows, with small links a week either way. Replaced the month calendar card, which drew
/// the same week twice under a month title; "Next week ›" keeps any later night reachable, and "Last week: N cooked →"
/// (`MealPlanningView.foldLink`) is the way back.
struct PlanWeekBar: View {
    let weeksFromNow: Int
    let nights: [Date]
    let onStep: (Int) -> Void

    /// Far enough for a holiday or a month of planning; the old week arrows had no end either.
    static let furthestAhead = 52

    var body: some View {
        // Side by side when it fits; stacked at large type so neither the title nor a link truncates.
        ViewThatFits(in: .horizontal) {
            HStack(alignment: .firstTextBaseline, spacing: AppTheme.spacing8) {
                heading
                Spacer(minLength: AppTheme.spacing8)
                links
            }
            VStack(alignment: .leading, spacing: 0) {
                heading
                links
            }
        }
        .padding(.horizontal, AppTheme.spacing4)
    }

    private var heading: some View {
        Text(Self.title(weeksFromNow: weeksFromNow, nights: nights))
            .font(.headline)
            .adaptiveForegroundColor()
            .accessibilityAddTraits(.isHeader)
    }

    private var links: some View {
        HStack(spacing: AppTheme.spacing16) {
            if weeksFromNow != 0 {
                // Back from ahead points left, forward from history points right.
                PlanTextLink("This week", systemImage: weeksFromNow > 0 ? "chevron.left" : "chevron.right",
                             leading: weeksFromNow > 0, id: "plan.thisWeek") { onStep(-weeksFromNow) }
            }
            if weeksFromNow >= 0, weeksFromNow < Self.furthestAhead {
                PlanTextLink(weeksFromNow == 0 ? "Next week" : "Week after", systemImage: "chevron.right",
                             leading: false, id: "plan.nextWeek") { onStep(1) }
            }
        }
    }

    /// "This week", "Next week", "Last week", else the nights' dates ("5 – 11 Dec").
    static func title(weeksFromNow: Int, nights: [Date]) -> String {
        switch weeksFromNow {
        case 0: return "This week"
        case 1: return "Next week"
        case -1: return "Last week"
        default:
            guard let first = nights.first, let last = nights.last else { return "" }
            return (first..<last).formatted(.interval.day().month(.abbreviated))
        }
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
