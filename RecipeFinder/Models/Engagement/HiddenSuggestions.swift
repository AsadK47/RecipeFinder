import Foundation

/// What Discover leaves out for the cook's food preferences (owner #30, Diet D): the chip's "12 hidden" and the sheet
/// that lists them, each with its reason ("Has milk"). Built from `RecipeDietNotice.cardNotices`, whose `cardMark` is
/// set exactly when `FoodPreferenceMatcher.fits` leaves a recipe out — so the list and the feed can't disagree.
struct HiddenSuggestions: Equatable, Identifiable {
    struct Entry: Equatable, Identifiable {
        let recipe: RecipeModel
        let notice: RecipeDietNotice
        var id: UUID { recipe.id }
        /// The Recipes card's short mark: "Has milk", "Not vegetarian +1", "Can't check".
        var reason: String { notice.cardMark ?? "" }
    }

    /// Left-out recipes, by name.
    let entries: [Entry]

    /// Presented with `.sheet(item:)`: a different list is a different sheet.
    var id: [UUID] { entries.map(\.id) }

    static var none: HiddenSuggestions { HiddenSuggestions(entries: []) }

    private init(entries: [Entry]) { self.entries = entries }

    init(recipes: [RecipeModel], preferences: FoodPreferences) {
        let notices = RecipeDietNotice.cardNotices(for: recipes, preferences: preferences)
        entries = recipes
            .compactMap { recipe in notices[recipe.id].map { Entry(recipe: recipe, notice: $0) } }
            .sorted { $0.recipe.name.localizedStandardCompare($1.recipe.name) == .orderedAscending }
    }

    var count: Int { entries.count }

    /// The chip's words: "12 hidden"; nil when nothing is hidden.
    var countLabel: String? { entries.isEmpty ? nil : "\(count) hidden" }

    /// What VoiceOver says for it: "12 recipes hidden".
    var spokenCountLabel: String? {
        entries.isEmpty ? nil : "\(count) \(count == 1 ? "recipe" : "recipes") hidden"
    }
}
