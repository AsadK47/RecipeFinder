import Foundation

/// What the recipe page says about food (owner #27): a "Contains: milk, egg" line read from the ingredients, and a
/// warning when the recipe clashes with the cook's `FoodPreferences` ("Has milk – you avoid this"). Built from
/// `FoodPreferenceMatcher`, so the page warns exactly when Discover and Plan would leave the recipe out (a recipe
/// with no readable ingredients warns that it can't be checked). Never a
/// free-from claim: nothing found means no Contains line, and the card always ends "Always check labels."
struct RecipeDietNotice: Equatable, Sendable {

    typealias Allergen = FoodPreferences.Allergen

    /// Allergens the title or ingredients may contain, in the FSA's order.
    let contains: [Allergen]
    /// What clashes with the cook's preferences, in words: avoided allergens, then an unmet diet, then dislikes.
    let clashes: [String]
    /// The cook avoids allergens or keeps a diet, but no ingredient line says what it is: we can't check.
    let cannotCheck: Bool
    /// The cook avoids allergens or keeps a diet, and none of it was spotted (still never "free from").
    let noneSpotted: Bool

    init(recipe: RecipeModel, preferences: FoodPreferences) {
        let checksIngredients = !preferences.diets.isEmpty || !preferences.excludedAllergens.isEmpty
        let known = FoodPreferenceMatcher.hasKnownIngredients(recipe)
        contains = FoodPreferenceMatcher.allergens(in: recipe)
        var words: [String] = []
        if known {
            let excluded = preferences.excludedAllergens
            words = contains.filter(excluded.contains).map(Self.name)
            if let diet = Self.dietClash(FoodPreferenceMatcher.unmetDiets(preferences.diets, recipe)) {
                words.append(diet)
            }
        }
        for dislike in FoodPreferenceMatcher.dislikes(in: recipe, preferences) {
            let word = dislike.lowercased()
            if !words.contains(where: { Self.sameWord($0, word) }) { words.append(word) }
        }
        clashes = words
        cannotCheck = checksIngredients && !known
        noneSpotted = checksIngredients && known && words.isEmpty
    }

    /// Nothing to show: no allergen found, and nothing about the cook's preferences to say.
    var isEmpty: Bool { contains.isEmpty && clashes.isEmpty && !cannotCheck && !noneSpotted }

    /// "Contains: milk, egg"; nil when no allergen word was found (never "free from").
    var containsLine: String? {
        guard !contains.isEmpty else { return nil }
        return "Contains: " + contains.map(Self.name).joined(separator: ", ")
    }

    /// "Has milk – you avoid this", "Has milk and mushrooms – you avoid these"; nil when nothing clashes.
    var warning: String? {
        if let list = Self.spokenList(clashes) {
            return "Has \(list) – you avoid \(clashes.count == 1 ? "this" : "these")"
        }
        return cannotCheck ? Self.cannotCheckWarning : nil
    }

    static let cannotCheckWarning = "Ingredients not listed – we can't check this"

    /// The Recipes card's short mark (owner #28): "Has milk", "Not vegetarian +1", "Can't check"; nil exactly when
    /// `warning` is nil, so a card is marked exactly when Fits you would hide it.
    var cardMark: String? {
        if let first = clashes.first {
            let word = Self.dietCardWords[first] ?? "Has \(first)"
            return clashes.count > 1 ? "\(word) +\(clashes.count - 1)" : word
        }
        return cannotCheck ? "Can't check" : nil
    }

    /// What VoiceOver says for the card mark: "Doesn't fit your food preferences: has milk and egg".
    var spokenCardMark: String? {
        if let list = Self.spokenList(clashes) { return "Doesn't fit your food preferences: has \(list)" }
        return cannotCheck ? "Ingredients not listed, can't check against your food preferences" : nil
    }

    /// The notices of the recipes that clash with `preferences` (a `cardMark` each), by recipe id; empty when
    /// nothing narrows.
    static func cardNotices(for recipes: [RecipeModel], preferences: FoodPreferences) -> [UUID: RecipeDietNotice] {
        guard preferences.narrowsSuggestions else { return [:] }
        var notices: [UUID: RecipeDietNotice] = [:]
        for recipe in recipes {
            let notice = RecipeDietNotice(recipe: recipe, preferences: preferences)
            if notice.cardMark != nil { notices[recipe.id] = notice }
        }
        return notices
    }

    /// Said when the cook's preferences were checked and nothing turned up.
    var noneSpottedLine: String? {
        noneSpotted ? "Nothing you avoid spotted in the ingredients." : nil
    }

    /// The everyday label word for an allergen ("gluten", "tree nuts").
    static func name(_ allergen: Allergen) -> String {
        switch allergen {
        case .cerealsWithGluten: "gluten"
        case .eggs: "egg"
        case .treeNuts: "tree nuts"
        default: allergen.title.lowercased()
        }
    }

    /// An unmet diet in words. Not "meat": the diet words also count parmesan (rennet), gelatine and plain stock.
    private static func dietClash(_ unmet: Set<FoodPreferences.Diet>) -> String? {
        if unmet.contains(.vegetarian) { return vegetarianClash }
        if unmet.contains(.pescatarian) { return pescatarianClash }
        if unmet.contains(.vegan) { return veganClash }
        return nil
    }

    private static let vegetarianClash = "non-vegetarian ingredients"
    private static let pescatarianClash = "non-pescatarian ingredients"
    private static let veganClash = "non-vegan ingredients"

    /// A diet clash fits a card as "Not vegetarian" rather than "Has non-vegetarian ingredients".
    private static let dietCardWords = [
        vegetarianClash: "Not vegetarian", pescatarianClash: "Not pescatarian", veganClash: "Not vegan"
    ]

    /// "eggs" and "egg" are one word here.
    private static func sameWord(_ lhs: String, _ rhs: String) -> Bool {
        func folded(_ text: String) -> String {
            text.split(separator: " ").map { EnglishPlural.singular(String($0)) }.joined(separator: " ")
        }
        return folded(lhs) == folded(rhs)
    }

    /// "a", "a and b", "a, b and c".
    private static func spokenList(_ items: [String]) -> String? {
        guard let last = items.last else { return nil }
        guard items.count > 1 else { return last }
        return items.dropLast().joined(separator: ", ") + " and " + last
    }
}
