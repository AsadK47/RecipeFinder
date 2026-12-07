import SwiftUI

/// One quiet line under Plan's picked day (Plan redesign (4), owner 2026-12-07): kitchen items going off and a main
/// that uses them — "Use soon: Lemons, Spinach → Classic Fish Pie". A tap plans it as that day's dinner
/// (`UseSoon.planLine` decides when it shows). Plain text: the week's one filled button stays Plan's own.
struct PlanUseSoonLine: View {
    let line: UseSoonPair
    let onPlan: () -> Void

    var body: some View {
        Button(action: onPlan) {
            HStack(alignment: .firstTextBaseline, spacing: AppTheme.spacing6) {
                Image(systemName: "leaf")
                    .accessibilityHidden(true)
                Text(line.planText)
                    .lineLimit(2)
                    .multilineTextAlignment(.leading)
            }
            .font(.subheadline)
            .adaptiveSecondaryForeground()
            .frame(maxWidth: .infinity, minHeight: AppTheme.height44, alignment: .leading)
            .padding(.horizontal, AppTheme.spacing12)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel("Use soon: \(line.itemNames.joined(separator: ", ")). \(line.recipe.name)")
        .accessibilityHint("Plans it as this day's dinner")
        .accessibilityIdentifier("plan.useSoon")
    }
}
