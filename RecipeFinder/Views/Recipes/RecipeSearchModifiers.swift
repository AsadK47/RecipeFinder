import SwiftUI

// Only genuinely boolean sheets live here. The share-import and wizard sheets are data-carrying and are presented
// directly via `.sheet(item:)` in RecipeSearchView, so their content rebuilds from the value (no stale first render).
struct SheetPresentationModifier: ViewModifier {
    @Binding var showFilters: Bool

    let filterSheet: AnyView
    /// ContentView's add-recipe flow; a sheet can't present while Filters is up, so it runs once Filters has closed.
    let onAddRecipe: () -> Void
    /// A collection's empty picker (pushed inside Filters) asked to add a recipe (F11).
    @State private var addRecipeAfterFilters = false

    init(showFilters: Binding<Bool>, filterSheet: some View, onAddRecipe: @escaping () -> Void) {
        self._showFilters = showFilters
        self.filterSheet = AnyView(filterSheet)
        self.onAddRecipe = onAddRecipe
    }

    func body(content: Content) -> some View {
        content
            .sheet(isPresented: $showFilters, onDismiss: {
                guard addRecipeAfterFilters else { return }
                addRecipeAfterFilters = false
                onAddRecipe()
            }) {
                filterSheet
                    .environment(\.openAddRecipe, OpenAddRecipeAction {
                        addRecipeAfterFilters = true
                        showFilters = false
                    })
            }
    }
}

/// Opens the add-recipe flow from a screen that may sit inside a sheet (F11). The default posts `.openAddRecipe` for
/// ContentView, which works with no sheet up; Recipes' Filters replaces it to close itself first, since a sheet
/// presented over another is silently dropped.
struct OpenAddRecipeAction {
    let run: @MainActor () -> Void

    @MainActor func callAsFunction() { run() }
}

private struct OpenAddRecipeKey: EnvironmentKey {
    static var defaultValue: OpenAddRecipeAction {
        OpenAddRecipeAction { NotificationCenter.default.post(name: .openAddRecipe, object: nil) }
    }
}

extension EnvironmentValues {
    var openAddRecipe: OpenAddRecipeAction {
        get { self[OpenAddRecipeKey.self] }
        set { self[OpenAddRecipeKey.self] = newValue }
    }
}

struct FilterCacheUpdateModifier: ViewModifier {
    let filterCriteria: RecipeFilterCriteria
    let recipes: [RecipeModel]
    let updateAction: () -> Void

    func body(content: Content) -> some View {
        // Observe the whole criteria value (plus recipe list) instead of a hand-synced per-field list.
        content
            // Debounce criteria changes (~250 ms) so typing recomputes the list once the user pauses,
            // not on every keystroke. `.task(id:)` cancels the pending sleep when the criteria change
            // again, so only the final value after a pause runs `apply(to:)` over the whole library.
            .task(id: filterCriteria) {
                guard (try? await Task.sleep(for: .milliseconds(250))) != nil else { return }
                updateAction()
            }
            // Library load / add / delete must reflect immediately, not after the debounce.
            .onChange(of: recipes) { _, _ in updateAction() }
    }
}
