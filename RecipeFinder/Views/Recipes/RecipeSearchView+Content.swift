import SwiftUI

// Recipes tab chrome: header, filter chips, sheets and the keyboard toolbar.
extension RecipeSearchView {
    var searchHeaderGroup: some View {
        RecipeSearchHeader(
            searchText: $filters.searchText,
            isSearchFocused: $isSearchFocused,
            onToggleFilters: { showFilters.toggle() },
            onAdd: startAddingRecipe,
            // An empty library has its own Add a recipe button, so the tip would say it twice.
            showsAddTip: !hasSeenAddRecipeTip && (isLoading || !recipes.isEmpty),
            onDismissAddTip: { hasSeenAddRecipeTip = true }
        )
    }

    /// Nothing in the library: whatever is typed or picked, a recipe is what fills the list (SHIP_BAR F11).
    var emptyLibrary: some View {
        ScrollView {
            EmptyStateView(
                icon: "fork.knife",
                title: "No recipes yet",
                message: "Add a recipe and it appears here",
                actionTitle: RecipePicker.EmptyAction.addRecipe.title,
                actionIcon: RecipePicker.EmptyAction.addRecipe.icon,
                onAction: addFirstRecipe,
                actionIdentifier: "recipes.empty.addRecipe"
            )
        }
    }

    /// Search and filters go first, or they could hide the recipe about to be added. Sort and Fits you are the cook's
    /// standing choices, so they stay.
    private func addFirstRecipe() {
        isSearchFocused = false
        filters = RecipeFilterCriteria(sortOrder: filters.sortOrder, fitsYouOnly: filters.fitsYouOnly)
        selectedCollectionID = nil
        startAddingRecipe()
    }

    private func startAddingRecipe() {
        hasSeenAddRecipeTip = true
        onAddRecipe()
    }

    var activeFiltersSection: some View {
        Group {
            if activeFilterCount > 0 {
                ActiveFiltersBar(
                    showFavoritesOnly: $filters.showFavoritesOnly,
                    fitsYouOnly: $filters.fitsYouOnly,
                    showsFitsYou: filterCriteria.fitsYouApplies,
                    availableIngredientsOnly: $filters.availableIngredientsOnly,
                    ingredientSearchText: $filters.ingredientSearchText,
                    selectedCategories: $filters.selectedCategories,
                    selectedDifficulties: $filters.selectedDifficulties,
                    selectedCookTimes: $filters.selectedCookTimes,
                    selectedDietaryFilters: $filters.selectedDietaryFilters,
                    selectedTags: $filters.selectedTags,
                    selectedCuisines: $filters.selectedCuisines,
                    selectedCollectionID: $selectedCollectionID,
                    availableCollections: collectionManager.collections,
                    onClearAll: clearAllFilters
                )
            }
        }
    }

    var filterSheet: some View {
        FilterSheet(
            categories: facets.categories,
            difficulties: RecipeLibraryFacets.difficulties,
            availableTags: facets.tags,
            availableCuisines: facets.cuisines,
            availableIngredients: availableIngredients,
            availableCollections: collectionManager.collections,
            selectedCategories: $filters.selectedCategories,
            selectedDifficulties: $filters.selectedDifficulties,
            selectedCookTimes: $filters.selectedCookTimes,
            selectedDietaryFilters: $filters.selectedDietaryFilters,
            selectedTags: $filters.selectedTags,
            selectedCuisines: $filters.selectedCuisines,
            sortOrder: $filters.sortOrder,
            ingredientSearchText: $filters.ingredientSearchText,
            availableIngredientsOnly: $filters.availableIngredientsOnly,
            showFavoritesOnly: $filters.showFavoritesOnly,
            selectedCollectionID: $selectedCollectionID,
            fitsYouSummary: foodPreferences.preferences.summary,
            fitsYouOnly: $filters.fitsYouOnly
        )
    }

    @ToolbarContentBuilder
    var keyboardToolbar: some ToolbarContent {
        ToolbarItemGroup(placement: .keyboard) {
            Spacer()
            Button {
                isSearchFocused = false
            } label: {
                Image(systemName: "keyboard.chevron.compact.down")
                    .adaptiveSecondaryForeground()
            }
        }
    }
}

/// "Imported …" / "Couldn't …" capsule that slides in at the top of Recipes after a share or save.
struct RecipeImportToast: View {
    let note: RecipeImportNote

    var body: some View {
        HStack(spacing: AppTheme.spacing8) {
            Image(systemName: note.symbol)
                .foregroundStyle(AppTheme.accentColor)

            Text(note.message)
                .font(.subheadline)
                .adaptiveForegroundColor()
                .lineLimit(2)
        }
        .padding(.horizontal, AppTheme.spacing16)
        .padding(.vertical, AppTheme.spacing12)
        .appCard(in: Capsule())
        .shadow(color: .black.opacity(0.15), radius: 8, y: 2)
        .padding(.top, AppTheme.spacing8)
        .padding(.horizontal, AppTheme.spacing20)
        .accessibilityElement(children: .combine)
    }
}
