import SwiftUI

/// The recipes Discover leaves out for the cook's food preferences (owner #30), each with its reason, so a hidden
/// recipe is one tap away rather than gone. A row opens the recipe; "Show everything" lifts the filter for this visit.
struct DiscoverHiddenSheet: View {
    /// Builds the list; called each time the list shows (first open, and back from a recipe that may have changed).
    let load: () -> HiddenSuggestions
    let onShowEverything: () -> Void

    @Environment(\.dismiss) private var dismiss
    @State private var hidden = HiddenSuggestions.none

    var body: some View {
        ScrollView {
            LazyVStack(alignment: .leading, spacing: AppTheme.cardVerticalSpacing) {
                Text("Your food preferences keep these out of Discover. Always check labels.")
                    .font(.subheadline)
                    .adaptiveSecondaryForeground()
                    .fixedSize(horizontal: false, vertical: true)
                    .accessibilityIdentifier("discover.hidden.intro")
                PrimaryButton("Show everything", systemImage: "square.grid.2x2", size: .compact, variant: .secondary) {
                    dismiss()
                    onShowEverything()
                }
                .accessibilityHint("Shows every recipe this time; your food preferences stay saved")
                .accessibilityIdentifier("discover.hidden.showEverything")
                ForEach(hidden.entries) { entry in
                    RecipeLink(recipe: entry.recipe, identifier: "discover.hidden.row") {
                        RecipeCard(recipe: entry.recipe, viewMode: .list, dietNotice: entry.notice)
                    }
                }
            }
            .padding(.horizontal, AppTheme.cardHorizontalPadding)
            .padding(.vertical, AppTheme.spacing8)
        }
        .onAppear { hidden = load() }
        .sheetCloseButton()
        .sheetScaffold("Hidden for you")
    }
}
