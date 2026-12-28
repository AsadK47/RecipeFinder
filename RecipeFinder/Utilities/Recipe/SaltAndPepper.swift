import Foundation

/// "Salt and freshly ground black pepper" is one line in a recipe and two things to buy. A buy name keeps one of them
/// ("Black Pepper") or lists the pair as a food of its own, beside the salt and the pepper of other recipes.
enum SaltAndPepper {
    /// How a recipe says which salt; in this pair any salt will do, so it lists as "Salt".
    private static let saltWords: Set<String> = [
        "sea", "kosher", "flaky", "flaked", "table", "rock", "himalayan", "pink", "maldon", "cooking", "fine", "finely", "ground", "coarse",
        "freshly", "celtic", "iodised", "iodized", "diamond", "crystal",
    ]
    /// How a recipe says which pepper. Closed on purpose: "red", "cayenne" and "bell" pepper are other foods.
    private static let pepperWords: Set<String> = [
        "freshly", "fresh", "ground", "cracked", "milled", "crushed", "coarsely", "finely", "coarse", "fine", "grated", "whole",
        "black", "white",
    ]
    private static let peppers: Set<String> = ["pepper", "peppercorns"]
    /// How much of either ("and 1/2 tsp pepper", "and a pinch of pepper").
    private static let measures: Set<String> = [
        "some", "of", "little", "few", "pinch", "pinches", "dash", "dashes", "grind", "grinds", "twist", "twists",
        "tsp", "teaspoon", "teaspoons", "tbsp", "tablespoon", "tablespoons",
    ]
    /// Said with a measure, as a number is. Without one it's the vegetable: "salt and 1 small pepper".
    private static let countWords: Set<String> = ["a", "good", "generous", "big", "large", "small"]
    /// Its use where no comma sets it apart ("salt and pepper to taste"). Closed on purpose: any other word may be a food to
    /// buy ("and garlic powder"), or make the two its flavour ("salt and pepper crisps").
    private static let useNote = #"\b(?:to taste|to season|to serve|for seasoning|for serving|as needed|as required|as desired|if desired|optional|each)\b"#
    private static let and = "and"
    private static let joiners: Set<String> = [and, "n", "plus"]

    /// ["Salt", "Black Pepper"] when `written` names both and no other food, the pepper by its kind (or both kinds); nil for anything else.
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
            : (before: pepperWords.union([and]), between: pepperWords.union(saltWords), after: [])
        // Peppercorns may be counted: they're never the vegetable.
        let mayCount = words[pepper] == "peppercorns"
        guard !joiners.isDisjoint(with: between),
              isSeasoning(before, described: described.before, mayCount: mayCount),
              isSeasoning(between, described: described.between.union(joiners), mayCount: mayCount),
              isSeasoning(after, described: described.after.union([and]), mayCount: mayCount) else { return nil }
        let kinds = ["black", "white"].filter(words.contains)
        return ["Salt"] + (kinds.isEmpty ? ["black"] : kinds).map { "\($0) \(words[pepper])".capitalized }
    }

    /// The foods `name` stands for at home or on the list: a "Salt And Pepper" row from before they were listed apart is both.
    static func foods(in name: String) -> [String] { names(in: name) ?? [name] }

    /// "Black Pepper" for a bare "pepper" beside other seasonings, when `words` say only its kind and how much of it.
    static func pepper(_ name: String, described words: [String]) -> String? {
        guard isSeasoning(words[...], described: pepperWords, mayCount: name == "peppercorns") else { return nil }
        return "\(words.contains("white") ? "white" : "black") \(name)".capitalized
    }

    /// "Black" or "freshly ground white", which leaves its pepper to the words after it.
    static func isKindAlone(_ words: some Collection<String>) -> Bool {
        pepperWords.isSuperset(of: words) && (words.contains("black") || words.contains("white"))
    }

    static func isSalt(_ words: [String]) -> Bool { isSeasoning(words[...], described: saltWords, mayCount: false) }

    /// `line` without its use ("to taste"), its salt flakes as salt.
    static func withoutUse(_ line: String) -> String {
        IngredientNameFormatter.withoutUseNotes(line).replacingOccurrences(of: useNote, with: " ", options: .regularExpression)
            .replacingOccurrences(of: "salt flakes", with: "salt")
    }

    /// The words of `line` without its use; a sign, comma or semicolon reads as "and".
    private static func words(in line: String) -> [String] {
        let food = withoutUse(line)
            .replacingOccurrences(of: SoldInTins.andSigns + "|[,;]", with: " \(and) ", options: .regularExpression)
        return IngredientWordMatcher.words(in: food)
    }

    /// Whether `words` say only which salt or pepper (`described`), and how much of it.
    static func isSeasoning(_ words: ArraySlice<String>, described: Set<String>, mayCount: Bool) -> Bool {
        let amount = words.filter { !described.contains($0) }
        return amount.isEmpty || (mayCount || amount.contains(where: isMeasure))
            && amount.allSatisfy { isMeasure($0) || countWords.contains($0) || $0.first?.isNumber == true }
    }

    /// "tsp", or a number with its unit ("1tsp").
    private static func isMeasure(_ word: String) -> Bool {
        measures.contains(word) || (word.first?.isNumber == true && word.last?.isLetter == true)
    }
}
