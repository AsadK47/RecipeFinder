import Foundation

/// What Discover leaves out for the cook's food preferences (owner #30, Diet D): the chip's "12 hidden" and the sheet
/// that lists them, each with its reason ("Has milk"). Built from `RecipeDietNotice.cardNotices`, whose `cardMark` is
/// set exactly when `FoodPreferenceMatcher.fits` leaves a recipe out — so the list and the feed can't disagree.
struct HiddenSuggestions: Equatable {
    struct Entry: Equatable, Identifiable {
        let recipe: RecipeModel
        let notice: RecipeDietNotice
        var id: UUID { recipe.id }
        /// The Recipes card's short mark: "Has milk", "Not vegetarian +1", "Can't check".
        var reason: String { notice.cardMark ?? "" }
    }

    /// Left-out recipes, by name.
    let entries: [Entry]

    static var none: HiddenSuggestions { HiddenSuggestions(entries: []) }

    private init(entries: [Entry]) { self.entries = entries }

    init(recipes: [RecipeModel], preferences: FoodPreferences) {
        let notices = RecipeDietNotice.cardNotices(for: recipes, preferences: preferences)
        entries = recipes
            .compactMap { recipe in notices[recipe.id].map { Entry(recipe: recipe, notice: $0) } }
            .sorted { $0.recipe.name.localizedStandardCompare($1.recipe.name) == .orderedAscending }
    }

    var count: Int { entries.count }

    /// The chip's words: "12 hidden"; nil when nothing is hidden. The chip takes its count from the feed's own pass
    /// (`DiscoveryFeedModel.leftOutCount`), so the reasons are only worked out when the sheet opens.
    /// `deviceLocale` is the phone's own (a seam for tests): the count ignores it, like `BritishDate.dayNumber`.
    static func countLabel(_ count: Int, deviceLocale: Locale = .current) -> String? {
        count > 0 ? "\(count.formatted(.number.locale(deviceLocale))) hidden" : nil
    }

    /// What VoiceOver says for it: "12 recipes hidden".
    static func spokenCountLabel(_ count: Int, deviceLocale: Locale = .current) -> String? {
        count > 0 ? "\(count.formatted(.number.locale(deviceLocale))) \(count == 1 ? "recipe" : "recipes") hidden" : nil
    }

    /// "1,234": Latin digits and a British separator whatever the device language, so the English words around the
    /// count never carry "٣" (SHIP_BAR F10, like `BritishDate.dayNumber`).
    private static func digits(_ count: Int) -> String {
        count.formatted(.number.locale(BritishDate.locale))
    }
}
