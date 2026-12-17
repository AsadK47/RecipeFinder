import SwiftUI

/// Shows all recipes in a collection; a row's ⋯ or a long-press removes one, and the toolbar ⋯ renames or deletes the
/// collection (the grid's long-press menu, made visible — SHIP_BAR F4).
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
    @State private var collectionToEdit: RecipeCollection?
    @State private var collectionToDelete: RecipeCollection?
    @Environment(\.dismiss) private var dismiss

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
                // Three equal 44 pt targets, no gap: the frames already space the glyphs evenly (Screen rule 2).
                HStack(spacing: 0) {
                    if !collectionRecipes.isEmpty {
                        Button {
                            addAllToShoppingList()
                        } label: {
                            Image(systemName: "cart.badge.plus")
                                .adaptiveForegroundColor()
                                .frame(minWidth: 44, minHeight: 44)
                                .contentShape(Rectangle())
                        }
                        .accessibilityLabel("Add all ingredients to groceries")
                    }
                    Button {
                        HapticManager.shared.light()
                        showAddRecipes = true
                    } label: {
                        Image(systemName: "plus")
                            .adaptiveForegroundColor()
                            .frame(minWidth: 44, minHeight: 44)
                            .contentShape(Rectangle())
                    }
                    .accessibilityLabel("Add Recipes")
                    Menu {
                        Button {
                            collectionToEdit = currentCollection
                        } label: {
                            Label("Rename / Recolour", systemImage: "pencil")
                        }
                        Button(role: .destructive) {
                            collectionToDelete = currentCollection
                        } label: {
                            Label("Delete Collection", systemImage: "trash")
                        }
                    } label: {
                        Image(systemName: "ellipsis.circle")
                            .adaptiveForegroundColor()
                            .frame(minWidth: 44, minHeight: 44)
                            .contentShape(Rectangle())
                    }
                    .accessibilityLabel("More for \(currentCollection.name)")
                    .accessibilityIdentifier("collection.more")
                }
            }
        }
        .sheet(item: $collectionToEdit) { collection in
            EditCollectionSheet(collection: collection, manager: manager)
        }
        // The collection is gone, so its screen closes rather than show a stale copy.
        .deleteCollectionAlert($collectionToDelete, manager: manager) { dismiss() }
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
                        RecipeRow(recipe: recipe, trailingReserve: RecipeRow.menuReserve)
                    }
                    // `.swipeActions` only works inside a List; in this LazyVStack it never fired.
                    .contextMenu {
                        removeButton(recipe)
                    }
                    .accessibilityAction(named: "Remove from Collection") { remove(recipe) }
                    // The long-press's visible twin (SHIP_BAR F4): over the link, not inside it, so a tap opens the
                    // menu rather than the recipe; the row keeps its last 32 pt clear for it.
                    .overlay(alignment: .trailing) {
                        RowMenuButton(accessibilityLabel: "More for \(recipe.name)", bleedsIntoPadding: false) {
                            removeButton(recipe)
                        }
                        .accessibilityIdentifier("collection.recipe.more")
                    }
                }
            }
            .padding(.horizontal, AppTheme.spacing16)
            .padding(.vertical, AppTheme.spacing12)
            .padding(.bottom, AppTheme.spacing100)
        }
    }

    private func removeButton(_ recipe: RecipeModel) -> some View {
        Button(role: .destructive) {
            remove(recipe)
        } label: {
            Label("Remove from Collection", systemImage: "minus.circle")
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
