import SwiftUI

/// Today's "Plan tomorrow" card, shown when nothing is more pressing (`TodayContextCard`): a one-tap pick for
/// tomorrow's open dinner. Tapping the row opens the recipe; "Plan it" stays frosted so "Cook this" keeps the one filled
/// button (Screen rule 1). The week itself lives on Plan (design pass, owner 2026-11-28 — "This week" left Today).
struct TodayPlanTomorrowCard: View {
    let recipe: RecipeModel
    let onOpen: () -> Void
    /// Plans `recipe` for tomorrow's dinner.
    let onPlan: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: AppTheme.spacing8) {
            TodaySectionHeader(title: "Plan tomorrow", id: "planTomorrow")

            ViewThatFits(in: .horizontal) {
                HStack(spacing: AppTheme.spacing12) {
                    openButton
                    planButton
                }
                VStack(alignment: .leading, spacing: AppTheme.spacing8) {
                    openButton
                    planButton
                }
            }
            .padding(AppTheme.spacing16)
            .appCard()
        }
        .accessibilityElement(children: .contain)
    }

    private var openButton: some View {
        Button(action: onOpen) {
            HStack(spacing: AppTheme.spacing12) {
                RecipeImageView(recipe: recipe, imageName: recipe.heroImageName, height: 56)
                    .frame(width: 56, height: 56)
                    .clipShape(RoundedRectangle(cornerRadius: AppTheme.cornerRadius10))
                    .accessibilityHidden(true)
                VStack(alignment: .leading, spacing: AppTheme.spacing2) {
                    Text("Tomorrow night")
                        .font(.caption.weight(.semibold))
                        .adaptiveSecondaryForeground()
                    Text(recipe.name)
                        .font(.body.weight(.semibold))
                        .adaptiveForegroundColor()
                        .multilineTextAlignment(.leading)
                        .lineLimit(2)
                }
                Spacer(minLength: 0)
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityElement(children: .combine)
        .accessibilityLabel("Plan tomorrow: \(recipe.name)")
        .accessibilityHint("Opens the recipe")
        .accessibilityIdentifier("today.planTomorrow")
    }

    private var planButton: some View {
        PrimaryButton("Plan it", systemImage: "plus", size: .compact, variant: .secondary, action: onPlan)
            // The pill stays compact; its tap target is the 44 pt minimum (Screen rule 2).
            .frame(minHeight: 44)
            .contentShape(Rectangle())
            .accessibilityLabel("Plan \(recipe.name) for tomorrow")
            .accessibilityInputLabels(["Plan it", "Plan \(recipe.name) for tomorrow"])
            .accessibilityIdentifier("today.planTomorrow.add")
    }
}
