import SwiftUI

/// Shows all recipes in a collection; swipe-to-delete removes from the collection.
struct CollectionDetailView: View {
    let collection: RecipeCollection
    @Environment(\.recipeStore) private var recipeStore
    private var recipes: [RecipeModel] { recipeStore.recipes }
    @Environment(\.collections) private var manager
    @State private var showAddRecipes = false
    /// The picker's empty library asked for the add-recipe flow (F11): run once the picker has fully closed, since a
    /// sheet presented mid-dismissal of another is silently dropped.
    @State private var addRecipeAfterPicker = false
    @Environment(\.openAddRecipe) private var openAddRecipe
    @State private var shoppingListFeedback: String?

    private var collectionRecipes: [RecipeModel] {
        let ids = Set(currentCollection.recipeIDs)
        return recipes.filter { ids.contains($0.id) }
    }

    private var currentCollection: RecipeCollection {
        manager.collections.first { $0.id == collection.id } ?? collection
    }

    var body: some View {
        ZStack {
            AppBackground()

            if collectionRecipes.isEmpty {
                emptyState
            } else {
                recipeList
            }
        }
        .appNavigationTitle(currentCollection.name)
        .toolbar {
            ToolbarItem(placement: .navigationBarTrailing) {
                HStack(spacing: AppTheme.spacing4) {
                    if !collectionRecipes.isEmpty {
                        Button {
                            addAllToShoppingList()
                        } label: {
                            Image(systemName: "cart.badge.plus")
                                .adaptiveForegroundColor()
                        }
                        .accessibilityLabel("Add all ingredients to groceries")
                    }
                    Button {
                        HapticManager.shared.light()
                        showAddRecipes = true
                    } label: {
                        Image(systemName: "plus")
                            .adaptiveForegroundColor()
                    }
                    .accessibilityLabel("Add Recipes")
                }
            }
        }
        .sheet(isPresented: $showAddRecipes, onDismiss: {
            guard addRecipeAfterPicker else { return }
            addRecipeAfterPicker = false
            openAddRecipe()
        }) {
            RecipePickerForCollectionSheet(collection: currentCollection, recipes: recipeStore.browsableRecipes) {
                addRecipeAfterPicker = true
                showAddRecipes = false
            }
        }
        .toast($shoppingListFeedback)
    }

    private var recipeList: some View {
        ScrollView {
            LazyVStack(spacing: AppTheme.cardVerticalSpacing) {
                ForEach(collectionRecipes) { recipe in
                    RecipeLink(recipe: recipe) {
                        RecipeRow(recipe: recipe)
                    }
                    // `.swipeActions` only works inside a List; in this LazyVStack it never fired.
                    .contextMenu {
                        Button(role: .destructive) {
                            remove(recipe)
                        } label: {
                            Label("Remove from Collection", systemImage: "minus.circle")
                        }
                    }
                    .accessibilityAction(named: "Remove from Collection") { remove(recipe) }
                }
            }
            .padding(.horizontal, AppTheme.spacing16)
            .padding(.vertical, AppTheme.spacing12)
            .padding(.bottom, AppTheme.spacing100)
        }
    }

    private func remove(_ recipe: RecipeModel) {
        manager.remove(recipeID: recipe.id, from: currentCollection)
        HapticManager.shared.delete()
    }

    private func addAllToShoppingList() {
        let ingredientCount = collectionRecipes.flatMap { $0.ingredients }.count
        guard ingredientCount > 0 else { return }
        ShoppingListManager.shared.addIngredients(from: collectionRecipes)
        HapticManager.shared.success()
        let recipeCount = collectionRecipes.count
        shoppingListFeedback = "\(ingredientCount) ingredient\(ingredientCount == 1 ? "" : "s") from \(recipeCount) recipe\(recipeCount == 1 ? "" : "s") added"
    }

    private var emptyState: some View {
        EmptyStateView(
            icon: "tray",
            title: "No Recipes Yet",
            message: "Add your recipes to \u{201c}\(currentCollection.name)\u{201d} to keep them together.",
            actionTitle: "Add Recipes",
            actionIcon: "plus",
            onAction: { showAddRecipes = true }
        )
        .frame(maxHeight: .infinity)
    }
}
