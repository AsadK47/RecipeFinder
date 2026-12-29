import SwiftUI

/// Plan's one filled button (Screen rule 1), under the week. While a night ahead is empty it deals the Plan my week
/// deck; the day's Add / Pick dinner are plain, so this stays the one primary. A full week shows none: shopping lives in
/// Groceries' "From your plan" card. When the recipes couldn't be read it loads them again instead.
struct PlanMainAction: View {
    let action: PlanWeek.Action
    let onFill: () -> Void
    let onTryAgain: () -> Void

    var body: some View {
        switch action {
        case .fillTheWeek, .waitForRecipes:
            PrimaryButton("Fill the week for me", systemImage: "rectangle.stack.fill", fillWidth: true,
                          size: .large, isLoading: action == .waitForRecipes, action: onFill)
                // The spinner hides the title, so VoiceOver needs the name from here.
                .accessibilityLabel("Fill the week for me")
                .accessibilityHint(action == .waitForRecipes
                                   ? "Your recipes are still loading" : "Suggests a dinner for each free night")
                .accessibilityIdentifier("plan.planMyWeek")
        case .tryAgain, .tryingAgain:
            VStack(spacing: AppTheme.spacing12) {
                Text(action == .tryingAgain ? "Loading your recipes" : "Couldn't load your recipes")
                    .font(.subheadline)
                    .adaptiveSecondaryForeground()
                PrimaryButton("Try again", systemImage: "arrow.clockwise", fillWidth: true, size: .large,
                              isLoading: action == .tryingAgain, action: onTryAgain)
                    .accessibilityLabel("Try again")
                    .accessibilityIdentifier(action == .tryingAgain ? "plan.tryingAgain" : "plan.tryAgain")
            }
        case .none:
            EmptyView()
        }
    }
}
