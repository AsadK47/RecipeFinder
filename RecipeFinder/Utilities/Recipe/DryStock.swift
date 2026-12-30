import Foundation

/// Stock sold dry: "beef stock cubes", "chicken bouillon powder", "Oxo cubes". It files with the sauces and keeps for a year, where the
/// meat in its name keeps for days. Every list is closed, because a wrong long date is the danger: "beef and stock cubes" is meat too.
enum DryStock {
    /// The shelf-life table's name for it ("Soup mixes, dry bouillon").
    static let shelfLifeName = "bouillon"

    /// Whether `line` names dry stock and no other food; false when any word of it isn't known to leave it that.
    static func isNamed(in line: String) -> Bool {
        let parts = line.lowercased().split { ",()".contains($0) }.map(String.init)
        // Splitting into words would drop the sign that joins two foods: "beef & stock cubes".
        guard let food = parts.first, food.range(of: #"[^\p{L}\p{N}\s'’-]"#, options: .regularExpression) == nil,
              food.range(of: #"\s-|-\s"#, options: .regularExpression) == nil,
              parts.dropFirst().allSatisfy({ part in IngredientWordMatcher.words(in: part).allSatisfy { noteWords.contains($0) || isAmount($0) } })
        else { return false }
        var words = IngredientWordMatcher.words(in: food)[...]
        while let end = words.last, isAmount(end) { words = words.dropLast() }
        guard let form = words.popLast(), forms.contains(form), let stock = words.popLast(), stocks.contains(stock) else { return false }
        // Once it says what it's made from, all that may follow is the stock, or "or" and another: "500g chicken 1 stock cube" left out a comma.
        let source = words.drop { describingWords.contains($0) || isAmount($0) }
        return source.isEmpty || (source.count % 2 == 1 && source.enumerated().allSatisfy { $0.offset % 2 == 0 ? madeFrom.contains($0.element) : $0.element == "or" })
    }

    /// Whether `words` say dry stock anywhere, with whatever else.
    static func isMentioned(in words: [String]) -> Bool {
        zip(words, words.dropFirst()).contains { stocks.contains($0) && forms.contains($1) }
    }

    private static func isAmount(_ word: String) -> Bool {
        word.first?.isNumber == true || amountWords.contains(word)
    }

    private static let forms: Set<String> = ["cube", "cubes", "granules", "powder"]
    private static let stocks: Set<String> = ["bouillon", "broth", "oxo", "stock"]
    private static let madeFrom: Set<String> = [
        "beef", "chicken", "duck", "fish", "ham", "lamb", "mushroom", "onion", "pork", "prawn", "seafood", "shrimp", "turkey", "veal", "vegetable", "veggie",
    ]
    private static let describingWords: Set<String> = [
        "a", "box", "crumbled", "good", "goya", "halal", "quality", "organic", "low", "reduced", "salt", "sodium", "free", "gluten", "vegan", "vegetarian", "instant", "kallo", "knorr", "maggi", "of", "very",
    ]
    private static let amountWords: Set<String> = ["g", "pack", "x"]
    /// What a note may say of how it's used.
    private static let noteWords: Set<String> = [
        "about", "boiling", "crumbled", "crushed", "dissolved", "hot", "in", "l", "litre", "ml", "of", "optional", "taste", "to", "water",
    ]
}
