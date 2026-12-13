import SwiftUI

/// Settings › Recipes without pictures (owner 2026-12-13): the built-ins waiting for their picture, which Discover,
/// Recipes, search and Plan leave out (`PicturelessRecipes`). A row opens the normal recipe page, where *Add to my
/// recipes* brings that one into the library for good.
struct PicturelessRecipesView: View {
    @Environment(\.recipeStore) private var recipeStore
    @Environment(\.dismiss) private var dismiss
    /// Read when the list shows, not live: a row leaving while its recipe is pushed (the cook added, favourited or
    /// cooked it) would pop the recipe page mid-action. Nil until first shown, so the empty state never flashes.
    @State private var shown: [RecipeModel]?

    var body: some View {
        SettingsScreen("Recipes without pictures") {
            if let shown {
                if shown.isEmpty {
                    VStack(spacing: AppTheme.spacing12) {
                        Text("Every built-in recipe is in your library")
                            .font(.headline)
                            .adaptiveForegroundColor()
                            .multilineTextAlignment(.center)
                        PrimaryButton("Back to Settings", systemImage: "chevron.backward", size: .compact) { dismiss() }
                    }
                    .frame(maxWidth: .infinity)
                    .padding(.top, AppTheme.spacing40)
                } else {
                    Text("These built-in recipes are waiting for their pictures. Open one to read or cook it, and add it to your recipes to see it in Discover, Recipes and Plan.")
                        .font(.subheadline)
                        .adaptiveSecondaryForeground()
                        .fixedSize(horizontal: false, vertical: true)
                        .frame(maxWidth: .infinity, alignment: .leading)
                    LazyVStack(spacing: AppTheme.cardVerticalSpacing) {
                        ForEach(shown) { recipe in
                            RecipeLink(recipe: recipe, identifier: "pictureless.row") {
                                RecipeRow(recipe: recipe)
                            }
                        }
                    }
                }
            }
        }
        .onAppear { shown = recipeStore.picturelessRecipes }
    }
}
