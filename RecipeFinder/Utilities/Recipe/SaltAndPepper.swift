import Foundation

/// "Salt and freshly ground black pepper" is one line in a recipe and two things to buy. A buy name keeps one of them
/// ("Black Pepper") or lists the pair as a food of its own, beside the salt and the pepper of other recipes.
enum SaltAndPepper {
    /// How a recipe says which salt; in this pair any salt will do, so it lists as "Salt".
    private static let saltWords: Set<String> = [
        "sea", "kosher", "flaky", "flaked", "table", "rock", "himalayan", "pink", "maldon", "cooking", "fine", "finely", "ground", "coarse",
    ]
    /// How a recipe says which pepper. Closed on purpose: "red", "cayenne" and "bell" pepper are other foods.
    private static let pepperWords: Set<String> = [
        "freshly", "fresh", "ground", "cracked", "milled", "crushed", "coarsely", "finely", "coarse", "fine", "black", "white",
    ]
    private static let peppers: Set<String> = ["pepper", "peppercorns"]
    /// How much of either ("and 1/2 tsp pepper", "and a pinch of pepper").
    private static let amountWords: Set<String> = [
        "a", "of", "few", "some", "little", "good", "generous", "big", "small", "pinch", "pinches", "grind", "grinds", "twist", "twists",
        "tsp", "teaspoon", "teaspoons", "tbsp", "tablespoon", "tablespoons",
    ]
    /// Its use where no comma sets it apart ("salt and pepper to taste"). Closed on purpose: any other word may be a food to
    /// buy ("and garlic powder"), or make the two its flavour ("salt and pepper crisps").
    private static let useNote = #"\b(?:to taste|to season|for seasoning|as needed|as required|optional|each)\b"#
    private static let and = "and"
    private static let joiners: Set<String> = [and, "n", "plus"]

    /// ["Salt", "Black Pepper"] when `written` names both and no other food, the pepper by its kind; nil for anything else.
    static func names(in written: String) -> [String]? {
        // First, because every food comes through here and few name both.
        let lowercased = written.lowercased()
        guard lowercased.contains("salt"), lowercased.contains("pepper") else { return nil }
        let words = words(in: lowercased)
        guard let salt = words.firstIndex(of: "salt"), let pepper = words.firstIndex(where: peppers.contains) else { return nil }
        let before = words[..<min(salt, pepper)], between = words[(min(salt, pepper) + 1)..<max(salt, pepper)]
        let after = words[(max(salt, pepper) + 1)...]

        // A note on the pepper may follow it: "black pepper, freshly ground, and salt".
        let isSaltFirst = salt < pepper
        let described = isSaltFirst ? (before: saltWords, between: pepperWords, after: pepperWords)
            : (before: pepperWords, between: pepperWords.union(saltWords), after: [])
        guard !joiners.isDisjoint(with: between),
              before.allSatisfy({ described.before.contains($0) || isAmount($0) }),
              between.allSatisfy({ described.between.contains($0) || isAmount($0) || joiners.contains($0) }),
              after.allSatisfy({ described.after.contains($0) || $0 == and }) else { return nil }
        let kind = words.contains("white") ? "White" : "Black"
        return ["Salt", "\(kind) \(words[pepper].capitalized)"]
    }

    /// The words of `line` without its use; a sign or a comma reads as "and".
    private static func words(in line: String) -> [String] {
        let food = IngredientNameFormatter.withoutUseNotes(line)
            .replacingOccurrences(of: useNote, with: " ", options: .regularExpression)
            .replacingOccurrences(of: "salt flakes", with: "salt")
            .replacingOccurrences(of: SoldInTins.andSigns + "|,", with: " \(and) ", options: .regularExpression)
        return IngredientWordMatcher.words(in: food)
    }

    private static func isAmount(_ word: String) -> Bool {
        amountWords.contains(word) || word.first?.isNumber == true
    }
}
