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
    static func isNamed(in line: String) -> Bool { saysWhich(line) == true }

    /// Whether `line` names stock and no other food, plain "stock" too.
    static func isAny(in line: String) -> Bool { saysWhich(line) != nil }

    /// Whether the stock `line` names says what it's made from, or that it's homemade; nil when it names another food, or none.
    private static func saysWhich(_ line: String) -> Bool? {
        let written = CategoryClassifier.withoutNotes(line.lowercased())
            .replacingOccurrences(of: #"\b(?:home|freshly)[\s-]made\b"#, with: "homemade", options: .regularExpression)
            // Any other slash may join it to the meat: "chicken/broth".
            .replacingOccurrences(of: #"\b(bouillon|broths?|stocks?)\s*/\s*(?=(?:\w+\s+)?(?:bouillon|broths?|stocks?)\b)"#, with: "$1 or ", options: .regularExpression)
        guard let food = StockLine.foodWords(of: written, notes: noteWords) else { return nil }
        var saysWhich = false
        // The "beef" of "beef or chicken broth", until the broth it's short for.
        var shortFor: String?
        for (index, choice) in food.split(separator: "or", omittingEmptySubsequences: false).enumerated() {
            if index > 0, shortFor == nil, choice.last == "water", choice.dropLast().allSatisfy(describingWords.contains) { continue }
            var rest = choice.drop { describingWords.contains($0) || madeWords.contains($0) || StockLine.isAmount($0) }
            let isMade = !madeWords.isDisjoint(with: choice)
            // The first words of "homemade or shop-bought chicken broth".
            if rest.isEmpty, !choice.isEmpty, index == 0, food.last.map(stocks.contains) == true { continue }
            let source = rest.first.flatMap { madeFrom.contains($0) ? $0 : nil }
            if source != nil { rest = rest.dropFirst() }
            if let source, rest.isEmpty {
                // "500g lamb" and "leftover turkey" are the meat.
                guard shortFor == nil, !isMade, !choice.contains(where: isWeight) else { return nil }
                shortFor = source
                continue
            }
            let isBone = rest.first == "bone"
            if isBone { rest = rest.dropFirst() }
            guard rest.count == 1, let stock = rest.first, stocks.contains(stock) else { return nil }
            if let meat = shortFor {
                // So is the first choice in "chicken or broth", "chicken or chicken broth" and "prawn or 200ml fish stock".
                guard let source, source != meat, !isMade, !choice.contains(where: StockLine.isAmount) else { return nil }
                shortFor = nil
            }
            // Vegetable bouillon is mostly the powder, and files with the sauces by itself.
            let isPowder = stock == "bouillon" && source.map(plants.contains) == true
            saysWhich = saysWhich || (source != nil && !isPowder) || isBone || isMade
        }
        return shortFor == nil ? saysWhich : nil
    }

    /// Whether `note` says the cook made the stock, in words that say nothing of a jam: "made from the bones", "reserved from poaching".
    static func isCooksOwn(saidBy note: String) -> Bool {
        note.range(of: #"\b(?:left over|reserved from|(?<!cover )(?<!cover the )(?:bones|carcass))\b"#, options: [.regularExpression, .caseInsensitive]) != nil
    }

    /// `line` without a wish the shop's stock meets too: "chicken stock, preferably homemade".
    static func withoutWish(_ line: String) -> String {
        line.replacingOccurrences(of: #"\b(?:preferably|ideally)\s+(?:home[\s-]?made|fresh)\b"#, with: "", options: [.regularExpression, .caseInsensitive])
    }

    /// Whether `name` is stock kept back from the cooking: "reserved chicken broth". Reserved jam may still be the shop's.
    static func isReserved(_ name: String) -> Bool {
        IngredientWordMatcher.words(in: name).contains("reserved") && isAny(in: name)
    }

    private static func isWeight(_ word: String) -> Bool {
        word == "oz" || (StockLine.isAmount(word) && (word.hasSuffix("g") || word.hasSuffix("oz") || word.hasSuffix("lb")))
    }

    private static let madeFrom = DryStock.madeFrom.union(["crab", "lobster", "mutton", "oxtail", "shellfish", "veg", "venison"])
    private static let plants: Set<String> = ["mushroom", "onion", "veg", "vegetable", "veggie"]
    /// Meat or fish bouillon is as often the powder, so it takes the wet one's shorter date.
    private static let stocks: Set<String> = ["bouillon", "broth", "broths", "stock", "stocks"]
    private static let describingWords: Set<String> = [
        "a", "added", "best", "boiling", "bought", "brown", "carton", "clear", "cold", "dark", "fat", "free", "gluten", "good", "halal", "hot", "jar", "jars", "kallo", "knorr", "kosher",
        "less", "light", "low", "no", "of", "organic", "pouch", "quality", "range", "reduced", "rich", "salt", "shop", "sodium", "store", "strong", "swanson", "unsalted", "vegan", "vegetarian", "warm",
        // An import asks with the amount still on: "4 cups chicken broth (homemade)".
        "cartons", "cl", "cup", "cups", "l", "liter", "liters", "litre", "litres", "ml", "oz", "pint", "pints", "quart", "quarts", "tablespoon", "tablespoons",
        "tbsp", "teaspoon", "teaspoons", "tsp",
    ]
    private static let madeWords: Set<String> = ["chilled", "defrosted", "fresh", "freshly", "homemade", "leftover", "reserved", "thawed"]
    private static let noteWords = DryStock.noteWords.union(describingWords).union(madeWords).union([
        "as", "divided", "extra", "heated", "ideally", "more", "needed", "or", "plus", "preferably", "warmed",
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
