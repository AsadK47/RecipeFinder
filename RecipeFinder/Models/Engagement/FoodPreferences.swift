import Foundation

/// What the cook told us about how they eat (vision reset 2026-11-29: optional, never asked at launch). Tailors the
/// Discover feed through `FoodPreferenceMatcher`; stays on the device (`FoodPreferencesManager`, `LocalStore`).
/// Religious diets (Halal, Kosher) are deliberately absent: special-category data, and ingredients can't show them.
struct FoodPreferences: Codable, Equatable, Sendable {

    enum Diet: String, CaseIterable, Codable, Sendable, Identifiable {
        case vegetarian, vegan, pescatarian, glutenFree, dairyFree

        var id: String { rawValue }

        var title: String {
            switch self {
            case .vegetarian: "Vegetarian"
            case .vegan: "Vegan"
            case .pescatarian: "Pescatarian"
            case .glutenFree: "Gluten-free"
            case .dairyFree: "Dairy-free"
            }
        }
    }

    /// The UK FSA's 14 allergens, in the FSA's order.
    enum Allergen: String, CaseIterable, Codable, Sendable, Identifiable {
        case celery, cerealsWithGluten, crustaceans, eggs, fish, lupin, milk, molluscs, mustard, treeNuts, peanuts,
             sesame, soya, sulphites

        var id: String { rawValue }

        var title: String {
            switch self {
            case .celery: "Celery"
            case .cerealsWithGluten: "Cereals with gluten"
            case .crustaceans: "Crustaceans"
            case .eggs: "Eggs"
            case .fish: "Fish"
            case .lupin: "Lupin"
            case .milk: "Milk"
            case .molluscs: "Molluscs"
            case .mustard: "Mustard"
            case .treeNuts: "Tree nuts"
            case .peanuts: "Peanuts"
            case .sesame: "Sesame"
            case .soya: "Soya"
            case .sulphites: "Sulphites"
            }
        }

        /// The everyday word for the feed's chip ("Without: nuts, dairy").
        var shortName: String {
            switch self {
            case .cerealsWithGluten: "gluten"
            case .milk: "dairy"
            case .treeNuts: "nuts"
            default: title.lowercased()
            }
        }
    }

    var diets: Set<Diet> = []
    var avoid: Set<Allergen> = []
    /// Foods the cook would rather skip, as typed ("mushrooms", "coriander").
    var dislikes: [String] = []
    /// How many the cook usually cooks for; nil when not given.
    var householdSize: Int?

    static let empty = FoodPreferences()

    static let householdSizes = 1...12

    init(diets: Set<Diet> = [], avoid: Set<Allergen> = [], dislikes: [String] = [], householdSize: Int? = nil) {
        self.diets = diets
        self.avoid = avoid
        self.dislikes = dislikes
        self.householdSize = householdSize
    }

    /// Every field optional on decode, so a blob written before a field existed still loads.
    init(from decoder: any Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        diets = try container.decodeIfPresent(Set<Diet>.self, forKey: .diets) ?? []
        avoid = try container.decodeIfPresent(Set<Allergen>.self, forKey: .avoid) ?? []
        dislikes = try container.decodeIfPresent([String].self, forKey: .dislikes) ?? []
        householdSize = try container.decodeIfPresent(Int.self, forKey: .householdSize)
    }

    /// Dislikes trimmed, blanks and repeats (any case) dropped, in the order typed.
    var cleanDislikes: [String] {
        var seen = Set<String>()
        return dislikes.compactMap { raw in
            let text = raw.trimmingCharacters(in: .whitespacesAndNewlines)
            guard !text.isEmpty, seen.insert(text.lowercased()).inserted else { return nil }
            return text
        }
    }

    /// Whether anything here narrows the feed (household size alone doesn't).
    var narrowsSuggestions: Bool {
        !diets.isEmpty || !avoid.isEmpty || !cleanDislikes.isEmpty
    }

    /// Whether the cook has told us anything at all.
    var isEmpty: Bool { !narrowsSuggestions && householdSize == nil }

    /// Allergens to leave out: the ones chosen plus the ones a diet implies (gluten-free → gluten, dairy-free → milk).
    var excludedAllergens: Set<Allergen> {
        var result = avoid
        if diets.contains(.glutenFree) { result.insert(.cerealsWithGluten) }
        if diets.contains(.dairyFree) { result.insert(.milk) }
        return result
    }

    /// Adds a dislike unless it's blank or already there; returns whether it was added.
    @discardableResult
    mutating func addDislike(_ text: String) -> Bool {
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty, !cleanDislikes.contains(where: { $0.caseInsensitiveCompare(trimmed) == .orderedSame })
        else { return false }
        dislikes.append(trimmed)
        return true
    }

    /// How many words the chip names before "+N".
    static let summaryLimit = 3

    /// The feed chip's words: "Vegetarian · without: nuts, dairy", "Without: mushrooms"; nil when nothing narrows.
    var summary: String? {
        let eating = Diet.allCases
            .filter { [Diet.vegetarian, .vegan, .pescatarian].contains($0) && diets.contains($0) }
            .map(\.title)
        var without: [String] = []
        let excluded = excludedAllergens
        for allergen in Allergen.allCases where excluded.contains(allergen) {
            without.append(allergen.shortName)
        }
        for dislike in cleanDislikes where !without.contains(dislike.lowercased()) {
            without.append(dislike.lowercased())
        }
        let names = eating + without
        guard !names.isEmpty else { return nil }

        // Diet names first, then the "without" list, capped so the chip stays one line.
        let shownDiets = Array(eating.prefix(Self.summaryLimit))
        let shownWithout = Array(without.prefix(Self.summaryLimit - shownDiets.count))
        let hidden = names.count - shownDiets.count - shownWithout.count
        var text = shownDiets.joined(separator: ", ")
        if !shownWithout.isEmpty {
            text += text.isEmpty ? "Without: " : " · without: "
            text += shownWithout.joined(separator: ", ")
        }
        if hidden > 0 { text += " +\(hidden)" }
        return text
    }
}
