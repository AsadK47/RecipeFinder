import SwiftUI

/// Settings › Recipes without pictures (owner 2026-12-13): the built-ins waiting for their picture, which Discover,
/// Recipes, search and Plan leave out (`PicturelessRecipes`). A row opens the normal recipe page, where *Add to my
/// recipes* brings that one into the library for good.
struct PicturelessRecipesView: View {
    @Environment(\.recipeStore) private var recipeStore
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        SettingsScreen("Recipes without pictures") {
            if recipeStore.picturelessRecipes.isEmpty {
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
                    ForEach(recipeStore.picturelessRecipes) { recipe in
                        RecipeLink(recipe: recipe, identifier: "pictureless.row") {
                            RecipeRow(recipe: recipe)
                        }
                    }
                }
            }
        }
    }
}
