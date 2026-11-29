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
}
