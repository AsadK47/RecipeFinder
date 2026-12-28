import SwiftUI

// Split across files: chrome and sheets in `RecipeSearchView+Content.swift`, imports, browse requests and filter
// resets in `RecipeSearchView+Actions.swift`; state is internal (not private) only so those extensions can use it.
struct RecipeSearchView: View {
    @Environment(\.recipeStore) var recipeStore
    /// What this tab browses: the library without untouched built-ins that have no picture (`PicturelessRecipes`);
    /// reading it in a body re-renders that view on any write. Opening by id and duplicate checks use the whole library.
    var recipes: [RecipeModel] { recipeStore.browsableRecipes }
    /// True while the library is still fetching on launch, so empty `recipes` shows a skeleton, not the empty state.
    var isLoading: Bool = false
    /// One-time tip for "+", which replaced the Import tab.
    @AppStorage(PreferenceKey.hasSeenAddRecipeTip.rawValue) var hasSeenAddRecipeTip = false
    @State var showFilters = false
    /// What the cook typed, picked and sorted. Its kitchen and collection fields stay empty — read it through
    /// `filterCriteria`, which adds them, never directly (`activeCount`/`apply` would miss the collection chip).
    @State var filters = RecipeFilterCriteria()
    @State var sharedImportURL: SharedImportURL?
    @State var sharedWizardPrefill: RecipeWizardView.PrefilledRecipeData?
    @State var importToast: RecipeImportNote?
    @State var recipeToDelete: RecipeModel?
    @State var cachedFilteredRecipes: [RecipeModel] = []
    /// The filter sheet's courses, tags and cuisines; rebuilt when the library changes, not in `body`.
    @State var facets = RecipeLibraryFacets()
    @FocusState var isSearchFocused: Bool
    @Environment(\.collections) var collectionManager
    @Environment(\.foodPreferences) var foodPreferences
    /// Clash notices ("Has milk" on the card) for the shown recipes that clash with the cook's food preferences
    /// (owner #28); built with the list in `updateFilterCache`, not in `body`.
    @State var cardNotices: [UUID: RecipeDietNotice] = [:]
    /// Recipes Fits you hides when the list is empty, for the empty state's "Show all"; 0 otherwise.
    @State var hiddenByFitsYou = 0
    @State var selectedCollectionID: UUID? = nil
    @State var navigationPath = NavigationPath()
    /// Changed to rebuild the stack at its root (see `applyBrowseRequest`).
    @State var stackID = UUID()
    // Refreshed on appear so RecipeDetailView pantry toggles don't re-render this buried view and re-run apply(to:) 3x per toggle.
    @State var availableIngredients: Set<String> = []

    /// Current filters as a plain value; filtering/sorting lives in `RecipeFilterCriteria` to stay out of `body` and be unit tested.
    var filterCriteria: RecipeFilterCriteria {
        var c = filters
        c.availableIngredients = availableIngredients
        c.foodPreferences = foodPreferences.preferences
        c.selectedCollectionRecipeIDs = selectedCollectionID
            .flatMap { collectionManager.collection(withID: $0) }
            .map { Set($0.recipeIDs) }
        return c
    }

    var activeFilterCount: Int {
        filterCriteria.activeCount
    }

    /// Opens the add-recipe sheet, presented by the app root so badge celebrations can wait for it to close.
    let onAddRecipe: () -> Void
    /// "More <cuisine> recipes" from a recipe screen; held by the app root so it survives this tab not existing yet.
    @Binding var browseRequest: RecipeBrowseRequest?
    /// A recipe to open (Siri / Shortcuts), held by the app root for the same reason; cleared once opened.
    @Binding var openRequest: RecipeOpenRequest?

    init(isLoading: Bool = false, browseRequest: Binding<RecipeBrowseRequest?> = .constant(nil),
         openRequest: Binding<RecipeOpenRequest?> = .constant(nil), onAddRecipe: @escaping () -> Void = {}) {
        self.isLoading = isLoading
        self._browseRequest = browseRequest
        self._openRequest = openRequest
        self.onAddRecipe = onAddRecipe
        // Seed from the shared store (the env default) so the first frame isn't an empty-state flash.
        // Food preferences too, so a clashing recipe doesn't flash in before the first filter pass.
        var seed = RecipeFilterCriteria()
        seed.foodPreferences = FoodPreferencesManager.shared.preferences
        _cachedFilteredRecipes = State(initialValue: seed.apply(to: RecipeStore.shared.browsableRecipes))
    }

    var body: some View {
        NavigationStack(path: $navigationPath) {
            mainContentView
                .appNavigationChrome()
                .toolbar { keyboardToolbar }
                .modifier(SheetPresentationModifier(
                    showFilters: $showFilters,
                    filterSheet: filterSheet,
                    onAddRecipe: onAddRecipe
                ))
                .recipeDeleteFlow(pending: $recipeToDelete)
                .sheet(item: $sharedImportURL) { shared in
                    AddRecipeImportFlow(source: .from(shared.url), existingNames: recipeStore.recipes.map { $0.name }) { importedRecipe in
                        addRecipe(importedRecipe, as: .imported)
                    }
                }
                .sheet(item: $sharedWizardPrefill) { prefill in
                    RecipeWizardView(prefilledData: prefill) { newRecipe in
                        addRecipe(newRecipe, as: .added)
                    }
                }
                .modifier(FilterCacheUpdateModifier(
                    filterCriteria: filterCriteria,
                    recipes: recipes,
                    updateAction: updateFilterCache
                ))
                .navigationDestination(for: RecipeOpenRequest.self) { request in
                    if let recipe = recipeStore.recipes.first(where: { $0.id == request.recipeId }) {
                        RecipeDetailView(recipe: recipe, startsCooking: request.startsCooking)
                    }
                }
        }
        .id(stackID)
        .onAppear {
            availableIngredients = Set(KitchenInventoryManager.shared.items.map { $0.name.lowercased() })
            updateFilterCache()
            checkSharedImportInbox()
            updateDerivedMetadata()
            applyBrowseRequest()
            openPendingRecipeIfAvailable()
        }
        .onChange(of: browseRequest) { _, _ in applyBrowseRequest() }
        .onChange(of: openRequest) { _, _ in openPendingRecipeIfAvailable() }
        // New preferences: Fits you is on again, as Discover's chip comes back.
        .onChange(of: foodPreferences.preferences) { _, _ in filters.fitsYouOnly = true }
        .onChange(of: recipes) { _, _ in
            updateDerivedMetadata()
            openPendingRecipeIfAvailable()
        }
        .task {
            let foreground = UIApplication.willEnterForegroundNotification
            for await _ in NotificationCenter.default.notifications(named: foreground).map({ _ in () }) {
                checkSharedImportInbox()
            }
        }
    }

    private var mainContentView: some View {
        ZStack(alignment: .top) {
            AppBackground()
            allRecipesContent

            if let importToast {
                RecipeImportToast(note: importToast)
                    .transition(.move(edge: .top).combined(with: .opacity))
                    .zIndex(1)
            }
        }
    }

    private var allRecipesContent: some View {
        VStack(spacing: 0) {
            searchHeaderGroup
            activeFiltersSection
            recipeContentArea
        }
    }

    private var recipeContentArea: some View {
        // Read the maintained cache directly (no filtering/hashing in `body`); updateFilterCache() keeps it current via onChange + onAppear.
        let current = cachedFilteredRecipes
        return Group {
            if recipeStore.couldNotReadLibrary, recipes.isEmpty {
                UnreadLibraryView(onTryAgain: { recipeStore.load() }, actionIdentifier: "recipes.tryAgain")
            } else if isLoading && recipes.isEmpty {
                RecipeListSkeleton()
            } else if recipes.isEmpty {
                emptyLibrary
            } else if current.isEmpty, hiddenByFitsYou > 0 {
                // Fits you hid them: say so, and one button shows them without losing the search.
                RecipeEmptyStateView(
                    clearActionTitle: "Show all",
                    message: RecipeFilterCriteria.fitsYouEmptyMessage(hidden: hiddenByFitsYou),
                    clearActionIcon: "eye",
                    onClearFilters: { filters.fitsYouOnly = false }
                )
            } else if current.isEmpty {
                RecipeEmptyStateView(
                    clearActionTitle: filterCriteria.clearActionTitle,
                    message: filterCriteria.emptyStateMessage,
                    onClearFilters: clearAllFilters
                )
            } else {
                RecipeResultsList(
                    filteredRecipes: current,
                    cardNotices: cardNotices,
                    onRequestDelete: { recipeToDelete = $0 },
                    onRefresh: refreshRecipesAsync
                )
            }
        }
    }

    // Identifiable wrapper so a shared import URL presents via `.sheet(item:)` — content rebuilds from the value
    // rather than reading a separately-set `@State`, which opened the import sheet with a nil URL on first run.
    struct SharedImportURL: Identifiable {
        let id = UUID()
        let url: String
    }
}
