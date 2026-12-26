import SwiftUI

/// The Recipes home's scroll: every recipe, or what the search and filters found, as one flat list (the feed is
/// Discover's; vision reset 2026-11-29).
struct RecipeResultsList: View {
    let filteredRecipes: [RecipeModel]
    /// `RecipeFilterCriteria.cardNotices` for the clashing recipes shown (Fits you off).
    var cardNotices: [UUID: RecipeDietNotice] = [:]
    let onRequestDelete: (RecipeModel) -> Void
    let onRefresh: () async -> Void

    var body: some View {
        ScrollView {
            LazyVStack(spacing: AppTheme.cardVerticalSpacing) {
                ForEach(filteredRecipes) { recipe in
                    navigationLink(for: recipe)
                }
            }
            .padding(.horizontal, AppTheme.cardHorizontalPadding)
            .padding(.bottom, AppTheme.cardHorizontalPadding)
        }
        .refreshable { await onRefresh() }
    }

    private func navigationLink(for recipe: RecipeModel) -> some View {
        RecipeLink(recipe: recipe) {
            RecipeCard(recipe: recipe, viewMode: .list, dietNotice: cardNotices[recipe.id])
        }
        .contextMenu {
            Button(role: .destructive) {
                onRequestDelete(recipe)
            } label: {
                Label("Delete recipe", systemImage: "trash.fill")
            }
        }
    }
}
