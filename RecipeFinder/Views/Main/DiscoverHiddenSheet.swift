import SwiftUI

/// The recipes Discover leaves out for the cook's food preferences (owner #30), each with its reason, so a hidden
/// recipe is one tap away rather than gone. A row opens the recipe; "Show everything" lifts the filter for this visit.
struct DiscoverHiddenSheet: View {
    let hidden: HiddenSuggestions
    let onShowEverything: () -> Void

    @Environment(\.dismiss) private var dismiss

    var body: some View {
        ScrollView {
            LazyVStack(alignment: .leading, spacing: AppTheme.cardVerticalSpacing) {
                Text("Your food preferences keep these out of Discover. Always check labels.")
                    .font(.subheadline)
                    .adaptiveSecondaryForeground()
                    .fixedSize(horizontal: false, vertical: true)
                    .accessibilityIdentifier("discover.hidden.intro")
                ForEach(hidden.entries) { entry in
                    RecipeLink(recipe: entry.recipe, identifier: "discover.hidden.row") {
                        RecipeCard(recipe: entry.recipe, viewMode: .list, dietNotice: entry.notice)
                    }
                }
                PrimaryButton("Show everything", systemImage: "square.grid.2x2", variant: .secondary) {
                    dismiss()
                    onShowEverything()
                }
                .accessibilityHint("Shows every recipe this time; your food preferences stay saved")
                .accessibilityIdentifier("discover.hidden.showEverything")
                .frame(maxWidth: .infinity)
                .padding(.top, AppTheme.spacing8)
            }
            .padding(.horizontal, AppTheme.cardHorizontalPadding)
            .padding(.vertical, AppTheme.spacing8)
        }
        .sheetCloseButton()
        .sheetScaffold("Hidden for you")
    }
}
