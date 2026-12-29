import SwiftUI

/// Add/remove recipes from a collection; `RecipeSelectionSheet` grid with a checkmark on selected.
struct RecipePickerForCollectionSheet: View {
    let collection: RecipeCollection
    let recipes: [RecipeModel]
    /// An empty library's way out (F11): the collection closes this sheet and opens the add-recipe flow. Required, so
    /// the empty state's button can't silently go missing.
    let onAddRecipe: () -> Void
    @Environment(\.collections) private var manager
    @State private var searchText = ""

    private var currentCollection: RecipeCollection {
        manager.collections.first { $0.id == collection.id } ?? collection
    }

    private var filteredRecipes: [RecipeModel] {
        guard !searchText.isEmpty else { return recipes }
        return recipes.filter { $0.name.localizedCaseInsensitiveContains(searchText) }
    }

    var body: some View {
        VStack(spacing: AppTheme.spacing12) {
            AppSearchField(text: $searchText, placeholder: "Search recipes…")
                .padding(.horizontal)

            LibraryContent(tryAgainIdentifier: "collectionPicker.tryAgain") {
                if filteredRecipes.isEmpty {
                    Spacer()
                    let action = RecipePicker.EmptyAction(libraryIsEmpty: recipes.isEmpty)
                    EmptyStateView(
                        icon: "book.closed",
                        title: recipes.isEmpty ? "No recipes yet" : "No results",
                        message: recipes.isEmpty
                            ? "Add recipes to your library to put them in this collection."
                            : "Try a different search.",
                        actionTitle: action.title,
                        actionIcon: action.icon,
                        onAction: emptyAction(action),
                        actionIdentifier: action.identifier
                    )
                    Spacer()
                } else {
                    ScrollView {
                        LazyVGrid(columns: [
                            GridItem(.flexible()),
                            GridItem(.flexible())
                        ], spacing: AppTheme.spacing16) {
                            ForEach(filteredRecipes) { recipe in
                                let isMember = currentCollection.contains(recipe.id)
                                Button {
                                    manager.toggle(recipeID: recipe.id, in: currentCollection)
                                    HapticManager.shared.selection()
                                } label: {
                                    CompactRecipeCard(recipe: recipe)
                                        .overlay(alignment: .topTrailing) {
                                            if isMember {
                                                Image(systemName: "checkmark.circle.fill")
                                                    .font(.title3)
                                                    .foregroundStyle(.white, collection.colorName.swiftUIColor)
                                                    .padding(AppTheme.spacing6)
                                            }
                                        }
                                        .overlay {
                                            if isMember {
                                                RoundedRectangle(cornerRadius: AppTheme.cornerRadius12)
                                                    .strokeBorder(collection.colorName.swiftUIColor, lineWidth: 2)
                                            }
                                        }
                                }
                                .buttonStyle(.plain)
                                .accessibilityIdentifier("collectionPicker.recipe")
                            }
                        }
                        .padding(.horizontal)
                        .padding(.bottom, AppTheme.spacing100)
                    }
                }
            }
        }
        .padding(.top, AppTheme.spacing8)
        .sheetCloseButton()
        .sheetScaffold("Add recipes")
    }

    private func emptyAction(_ action: RecipePicker.EmptyAction) -> () -> Void {
        switch action {
        case .clearSearch: return { searchText = "" }
        case .addRecipe: return onAddRecipe
        }
    }
}
