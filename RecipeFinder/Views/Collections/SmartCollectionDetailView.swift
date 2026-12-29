import SwiftUI

/// Read-only list of recipes matching a `SmartCollection` rule; mirrors `CollectionDetailView`.
struct SmartCollectionDetailView: View {
    let smartCollection: SmartCollection
    @Environment(\.recipeStore) private var recipeStore
    @Environment(\.dismiss) private var dismiss
    /// Rule-matched, so built-ins without a picture stay out like the rest of the tab (`PicturelessRecipes`).
    private var recipes: [RecipeModel] { recipeStore.browsableRecipes }


    private var matchingRecipes: [RecipeModel] {
        smartCollection.recipes(from: recipes)
    }

    var body: some View {
        ZStack {
            AppBackground()

            LibraryContent(tryAgainIdentifier: "smartCollection.tryAgain") {
                if matchingRecipes.isEmpty {
                    emptyState
                } else {
                    recipeList
                }
            }
        }
        .appNavigationTitle(smartCollection.name)
    }

    private var recipeList: some View {
        ScrollView {
            LazyVStack(spacing: AppTheme.cardVerticalSpacing) {
                ForEach(matchingRecipes) { recipe in
                    RecipeLink(recipe: recipe) {
                        RecipeRow(recipe: recipe)
                    }
                }
            }
            .padding(.horizontal, AppTheme.spacing16)
            .padding(.vertical, AppTheme.spacing12)
            .padding(.bottom, AppTheme.spacing100)
        }
    }

    /// Reached only when the last match leaves while this screen is open (the grid hides empty smart collections), and
    /// a new recipe can't fill Highly rated or Recently cooked, so the way out is back to the grid (F11).
    private var emptyState: some View {
        EmptyStateView(
            icon: smartCollection.systemImage,
            iconTint: smartCollection.color,
            title: "No recipes yet",
            message: "Recipes matching \u{201c}\(smartCollection.name)\u{201d} will show here.",
            actionTitle: "Back to collections",
            actionIcon: "chevron.left",
            onAction: { dismiss() }
        )
    }
}
