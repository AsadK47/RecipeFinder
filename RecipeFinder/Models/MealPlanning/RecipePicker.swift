import Foundation

/// Plan's recipe picker (vision reset 2026-11-29): what you cooked lately and your favourites first, then every
/// recipe; a search is one list of matches.
enum RecipePicker {
    struct Section: Identifiable, Equatable {
        let title: String
        let recipes: [RecipeModel]
        var id: String { title }
    }

    static let recentCount = 6

    static func sections(recipes: [RecipeModel], search: String) -> [Section] {
        let query = search.trimmingCharacters(in: .whitespacesAndNewlines)
        guard query.isEmpty else {
            let matches = recipes.filter { $0.name.localizedCaseInsensitiveContains(query) }
            return matches.isEmpty ? [] : [Section(title: "Results", recipes: matches)]
        }
        let recent = recipes
            .filter { $0.lastCookedAt != nil }
            .sorted { ($0.lastCookedAt ?? .distantPast) > ($1.lastCookedAt ?? .distantPast) }
            .prefix(recentCount)
        let favourites = recipes.filter(\.isFavorite)
        return [
            Section(title: "Recent", recipes: Array(recent)),
            Section(title: "Favourites", recipes: favourites),
            Section(title: "All recipes", recipes: recipes),
        ].filter { !$0.recipes.isEmpty }
    }

    /// What an empty picker offers (SHIP_BAR F11): a search that found nothing is cleared; an empty library gets a
    /// recipe added — clearing a blank search would change nothing.
    enum EmptyAction: Equatable {
        case clearSearch
        case addRecipe

        init(search: String) {
            self = search.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ? .addRecipe : .clearSearch
        }

        /// A collection's picker lists the whole library, so an empty library is what a recipe fills — clearing a
        /// search there would still show nothing.
        init(libraryIsEmpty: Bool) {
            self = libraryIsEmpty ? .addRecipe : .clearSearch
        }

        var title: String {
            switch self {
            case .clearSearch: "Clear search"
            case .addRecipe: "Add a recipe"
            }
        }

        /// Tells the picker's button from Discover's own "Add a recipe" in UI tests.
        var identifier: String {
            switch self {
            case .clearSearch: "picker.clearSearch"
            case .addRecipe: "picker.addRecipe"
            }
        }

        var icon: String {
            switch self {
            case .clearSearch: "xmark.circle.fill"
            case .addRecipe: "plus"
            }
        }

        var message: String {
            switch self {
            case .clearSearch: "Try a different search."
            case .addRecipe: "Add a recipe to your library to plan it here."
            }
        }
    }
}
