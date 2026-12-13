import SwiftUI

// Recipes tab actions: share-extension imports, deep links, requests from other tabs and filter resets.
extension RecipeSearchView {
    /// Back to the list, showing every recipe of the requested cuisine (other filters cleared so none hides one).
    func applyBrowseRequest() {
        guard let request = browseRequest else { return }
        browseRequest = nil
        var criteria = request.criteria(keepingSort: filters.sortOrder)
        // The cook's Fits you choice stays: it's how they eat, not a filter they picked for this search.
        criteria.fitsYouOnly = filters.fitsYouOnly
        returnToRoot()
        selectedCollectionID = nil
        filters = criteria
    }

    /// Navigates to a pending "OpenRecipe" deep link once its recipe is present in the loaded library; a no-op
    /// until then, so the request survives arriving before `recipes` loads instead of being dropped. Starts from the
    /// root so a recipe already open (or cooking) here makes way for the new one.
    func openPendingRecipeIfAvailable() {
        guard let request = openRequest, recipeStore.recipes.contains(where: { $0.id == request.recipeId }) else { return }
        openRequest = nil
        returnToRoot()
        navigationPath.append(request)
    }

    /// Handles the share-extension App Group inbox per `SharedImportPlan`: finished recipes saved with a toast, the
    /// first link opens the import sheet or the first text prefills the wizard, later ones wait for the next foreground.
    func checkSharedImportInbox() {
        let plan = SharedImportPlan(payloads: SharedImportInbox.consumePayloads())
        for data in plan.extracted {
            ingest(sharedRecipe: RecipeImportBuilder().build(from: data))
        }
        switch plan.interactive {
        case .url(let urlString): sharedImportURL = SharedImportURL(url: urlString)
        case .text(let text): Task { await importSharedText(text) }
        case nil: break
        }
        plan.requeue(storeURL: { SharedImportInbox.storeURL($0) }, storeText: { SharedImportInbox.storeText($0) })
    }

    /// Routes shared free text into the wizard for review (AI results never saved silently); toasts when no recipe is found.
    private func importSharedText(_ text: String) async {
        if let prefill = await RecipeTextImportRouter().prefill(for: text) {
            sharedWizardPrefill = prefill
        } else {
            showImportToast(.noRecipeInText)
        }
    }

    private func ingest(sharedRecipe recipe: RecipeModel) {
        let verdict = SharedImportPlan.verdict(for: recipe, existingNames: recipeStore.recipes.map { $0.name })
        if let note = RecipeImportNote.forShare(verdict, name: recipe.name) {
            showImportToast(note)
        } else {
            addRecipe(recipe, as: .imported)
        }
    }

    /// Adds a new/imported recipe optimistically then persists; on save failure it rolls back and alerts rather than vanishing on relaunch.
    func addRecipe(_ recipe: RecipeModel, as source: RecipeImportNote.SaveSource) {
        guard recipeStore.add(recipe) else {
            showImportToast(.saveFailed(name: recipe.name))
            return
        }

        HapticManager.shared.success()
        showImportToast(source.note(name: recipe.name))
    }

    private func showImportToast(_ note: RecipeImportNote) {
        withAnimation(.appGentle) {
            importToast = note
        }

        DispatchQueue.main.asyncAfter(deadline: .now() + 3.5) {
            withAnimation(.easeOut(duration: AppTheme.animationDuration08)) {
                importToast = nil
            }
        }
    }

    func updateDerivedMetadata() {
        facets = RecipeLibraryFacets(recipes: recipes)
    }

    /// Recomputes the displayed list only via `FilterCacheUpdateModifier` (debounced on criteria change, immediate on library change) + initial onAppear, so filter passes never run in `body`.
    func updateFilterCache() {
        let criteria = filterCriteria
        let results = criteria.apply(to: recipes)
        cachedFilteredRecipes = results
        // With Fits you on every shown recipe fits, so there is nothing to mark.
        cardMarks = criteria.fitsYouApplies
            ? [:] : RecipeDietNotice.cardMarks(for: results, preferences: criteria.foodPreferences)
    }

    /// Closes this tab's sheets and pops everything pushed, for requests that arrive from another tab.
    private func returnToRoot() {
        isSearchFocused = false
        showFilters = false
        // Rows push recipes with destination links, which aren't in `navigationPath`; a fresh stack pops them too.
        navigationPath = NavigationPath()
        stackID = UUID()
    }

    func clearAllFilters() {
        HapticManager.shared.medium()
        resetFilters()
    }

    private func resetFilters() {
        isSearchFocused = false
        withAnimation {
            filters = RecipeFilterCriteria()
            // Clear all means everything: Fits you too (the filter sheet turns it back on).
            filters.fitsYouOnly = false
            selectedCollectionID = nil
        }
    }

    /// Awaitable reload so pull-to-refresh keeps its spinner up until the fetch completes.
    func refreshRecipesAsync() async {
        await recipeStore.refresh()
    }
}
