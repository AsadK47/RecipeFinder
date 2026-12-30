import Foundation

/// Stock sold dry: "beef stock cubes", "chicken bouillon powder", "Oxo cubes". It files with the sauces and keeps for a year, where the
/// meat in its name keeps for days. Every list is closed, because a wrong long date is the danger: "beef and stock cubes" is meat too.
enum DryStock {
    /// The shelf-life table's name for it ("Soup mixes, dry bouillon").
    static let shelfLifeName = "bouillon"

    /// Whether `line` names dry stock and no other food; false when any word of it isn't known to leave it that.
    static func isNamed(in line: String) -> Bool {
        guard var words = StockLine.foodWords(of: line, notes: noteWords)?[...] else { return false }
        guard let form = words.popLast(), forms.contains(form), let stock = words.popLast(), stocks.contains(stock) else { return false }
        // Once it says what it's made from, all that may follow is the stock, or "or" and another: "500g chicken 1 stock cube" left out a comma.
        let source = words.drop { describingWords.contains($0) || StockLine.isAmount($0) }
        return source.isEmpty || (source.count % 2 == 1 && source.enumerated().allSatisfy { $0.offset % 2 == 0 ? madeFrom.contains($0.element) : $0.element == "or" })
    }

    /// Whether `words` say dry stock anywhere, with whatever else.
    static func isMentioned(in words: [String]) -> Bool {
        zip(words, words.dropFirst()).contains { stocks.contains($0) && forms.contains($1) }
    }

    private static let forms: Set<String> = ["cube", "cubes", "granules", "powder"]
    private static let stocks: Set<String> = ["bouillon", "broth", "oxo", "stock"]
    fileprivate static let madeFrom: Set<String> = [
        "beef", "chicken", "duck", "fish", "ham", "lamb", "mushroom", "onion", "pork", "prawn", "seafood", "shrimp", "turkey", "veal", "vegetable", "veggie",
    ]
    private static let describingWords: Set<String> = [
        "a", "box", "crumbled", "good", "goya", "halal", "quality", "organic", "low", "reduced", "salt", "sodium", "free", "gluten", "vegan", "vegetarian", "instant", "kallo", "knorr", "maggi", "of", "very",
    ]
    /// What a note may say of how it's used.
    fileprivate static let noteWords: Set<String> = [
        "about", "boiling", "crumbled", "crushed", "dissolved", "hot", "in", "l", "litre", "ml", "of", "optional", "taste", "to", "water",
    ]
}

/// Stock and broth sold wet: "chicken broth", "low-sodium beef stock", "bone broth". It files with the sauces and keeps for a carton's
/// week, where the meat in its name files with the meat. The lists are closed as `DryStock`'s are: "chicken thighs in broth" is chicken.
enum LiquidStock {
    /// The shelf-life table's name for the shop's, whatever it's made from: it has no row for lamb or fish.
    static let shelfLifeName = "chicken broth"

    /// Whether `line` names stock that says what it's made from, or that it's homemade, and no other food. Plain "stock" has a date and an aisle of its own.
    static func isNamed(in line: String) -> Bool {
        guard let food = StockLine.foodWords(of: CategoryClassifier.withoutNotes(line.lowercased()), notes: noteWords) else { return false }
        var saysWhich = false
        // The meat of "beef or chicken broth" needs the next choice to be made from something too: "chicken or broth" is chicken.
        var isOwedStock = false
        for (index, choice) in food.split(separator: "or", omittingEmptySubsequences: false).enumerated() {
            if index > 0, !isOwedStock, choice.last == "water", choice.dropLast().allSatisfy(describingWords.contains) { continue }
            var rest = choice.drop { describingWords.contains($0) || madeWords.contains($0) || StockLine.isAmount($0) }
            let isMade = !madeWords.isDisjoint(with: choice)
            let hasSource = rest.first.map(DryStock.madeFrom.contains) == true
            if hasSource { rest = rest.dropFirst() }
            if hasSource, rest.isEmpty {
                isOwedStock = true
                continue
            }
            let isBone = rest.first == "bone"
            if isBone { rest = rest.dropFirst() }
            guard rest.count == 1, let stock = rest.first, stocks.contains(stock), hasSource || !isOwedStock else { return false }
            isOwedStock = false
            saysWhich = saysWhich || hasSource || isBone || isMade
        }
        return saysWhich && !isOwedStock
    }

    /// Not bouillon, which is as often the powder.
    private static let stocks: Set<String> = ["broth", "stock"]
    private static let describingWords: Set<String> = [
        "a", "added", "best", "boiling", "brown", "carton", "clear", "cold", "dark", "fat", "free", "gluten", "good", "halal", "hot", "kallo", "knorr", "kosher",
        "light", "low", "no", "of", "organic", "pouch", "quality", "range", "reduced", "rich", "salt", "sodium", "strong", "swanson", "unsalted", "vegan", "vegetarian", "warm",
        // An import asks with the amount still on: "4 cups chicken broth (homemade)".
        "cartons", "cl", "cup", "cups", "l", "liter", "liters", "litre", "litres", "ml", "oz", "pint", "pints", "quart", "quarts", "tablespoon", "tablespoons",
        "tbsp", "teaspoon", "teaspoons", "tsp",
    ]
    private static let madeWords: Set<String> = ["chilled", "defrosted", "fresh", "freshly", "home", "homemade", "leftover", "made", "thawed"]
    private static let noteWords = DryStock.noteWords.union(describingWords).union(madeWords).union([
        "as", "bought", "divided", "extra", "heated", "more", "needed", "or", "plus", "preferably", "shop", "store", "warmed",
    ])
}

/// How a line naming stock is read, dry or wet.
private enum StockLine {
    /// The words of the food `line` names, without an amount after it; nil when a sign joins it to another food, or a note says a word not in `notes`.
    static func foodWords(of line: String, notes: Set<String>) -> [String]? {
        let parts = line.lowercased().split { ",()".contains($0) }.map(String.init)
        // Splitting into words would drop the sign that joins two foods: "beef & stock cubes".
        guard let food = parts.first, food.range(of: #"[^\p{L}\p{N}\s'’-]"#, options: .regularExpression) == nil,
              food.range(of: #"\s-|-\s"#, options: .regularExpression) == nil,
              parts.dropFirst().allSatisfy({ part in IngredientWordMatcher.words(in: part).allSatisfy { notes.contains($0) || isAmount($0) } })
        else { return nil }
        var words = IngredientWordMatcher.words(in: food)
        while let end = words.last, isAmount(end) { words.removeLast() }
        return words
    }

    static func isAmount(_ word: String) -> Bool {
        word.first?.isNumber == true || amountWords.contains(word)
    }

    private static let amountWords: Set<String> = ["g", "pack", "x"]
}
