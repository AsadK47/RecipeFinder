import SwiftUI

/// Read-only list of recipes matching a `SmartCollection` rule; mirrors `CollectionDetailView`.
struct SmartCollectionDetailView: View {
    let smartCollection: SmartCollection
    @Environment(\.recipeStore) private var recipeStore
    /// The empty state's way to fill it (F11): the same add-recipe flow as Recipes' +.
    @State private var showAddRecipe = false
    /// Rule-matched, so built-ins without a picture stay out like the rest of the tab (`PicturelessRecipes`).
    private var recipes: [RecipeModel] { recipeStore.browsableRecipes }


    private var matchingRecipes: [RecipeModel] {
        smartCollection.recipes(from: recipes)
    }

    var body: some View {
        ZStack {
            AppBackground()

            if matchingRecipes.isEmpty {
                emptyState
            } else {
                recipeList
            }
        }
        .appNavigationTitle(smartCollection.name)
        .sheet(isPresented: $showAddRecipe) {
            ImportView()
        }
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

    private var emptyState: some View {
        EmptyStateView(
            icon: smartCollection.systemImage,
            iconTint: smartCollection.color,
            title: "No Recipes Yet",
            message: "Recipes matching \u{201c}\(smartCollection.name)\u{201d} will appear here as you add them.",
            actionTitle: "Add a recipe",
            actionIcon: "plus",
            onAction: { showAddRecipe = true }
        )
    }
}
