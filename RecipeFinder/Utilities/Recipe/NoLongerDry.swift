import Foundation

/// Rice, pasta, noodles, grains and pulses whose name says they're cooked or fresh: "Leftover Rice", "Cooked Lentils", "Fresh Egg
/// Noodles". They're filed with the dry food, and would keep its months.
enum NoLongerDry {
    /// The most days `name` keeps in the fridge; nil for dry or packed food, and for food from another aisle.
    static func daysAtMost(name: String, category: String) -> Int? {
        guard category != "Canned & Jarred" else { return nil }
        let words = ownWords(of: name)
        let isCooked = isCooked(words)
        // FSA: cooked rice for no more than a day (food.gov.uk, "Student guide to food safety and hygiene"). In any aisle: "egg fried rice" is filed with the eggs.
        if namesRice(words), isCooked || (dryAisles.contains(category) && isFresh(words)) { return 1 }
        // Tofu is filed with the pulses but chilled already, and has its own date.
        guard !CategoryClassifier.namesTofu(CategoryClassifier.namingBeanCurdTofu(name).nameKey) else { return nil }
        guard dryAisles.contains(category) || (category == "Other" && !pasta.isDisjoint(with: words)) else { return nil }
        // FoodKeeper's cooked pasta, 3 to 5 days.
        return isCooked || isFresh(words) ? 3 : nil
    }

    /// "Fresh Egg Noodles" for "fresh egg noodles" and "egg noodles, fresh", whose `plainName` is the dry pack; nil for any other food, or
    /// when dried will do ("fresh or dried noodles").
    static func freshPastaName(of ingredient: Ingredient, plainName: String) -> String? {
        let parts = ingredient.name.split { ",()".contains($0) }.map { IngredientWordMatcher.words(in: String($0)) }
        guard let written = parts.first, namesPasta(ingredient.name), otherKinds.isDisjoint(with: parts.joined()),
              written.contains("fresh") || parts.dropFirst().first == ["fresh"],
              !IngredientWordMatcher.words(in: plainName.lowercased()).contains("fresh") else { return nil }
        return "Fresh \(plainName)"
    }

    /// Whether the food `line` opens with is pasta or noodles alone: not "spinach and pasta", whose "fresh" may be the spinach's.
    static func namesPasta(_ line: String) -> Bool {
        let food = line.lowercased().prefix { !",(".contains($0) }
        guard !food.contains(where: { "&+/".contains($0) }) else { return false }
        let words = IngredientWordMatcher.words(in: String(food)).map(EnglishPlural.singular)
        return joiners.isDisjoint(with: words) && words.last { !pastaPieces.contains($0) }.map(pastaNames.contains) == true
    }

    /// Singular. What "for" introduces is another dish: "rice for egg fried rice".
    private static func ownWords(of name: String) -> [String] {
        let joined = spelledApart.reduce(name.lowercased()) { $0.replacingOccurrences(of: $1.0, with: $1.1, options: .regularExpression) }
        return Array(IngredientWordMatcher.words(in: joined).map(EnglishPlural.singular).prefix { $0 != "for" })
    }

    private static func isCooked(_ words: [String]) -> Bool {
        // Half a bag of dry rice is left over too.
        if words.contains("leftover") { return stillDry.isDisjoint(with: words) }
        guard packs.isDisjoint(with: words) else { return false }
        let isCooked = words.indices.contains { cooked.contains(words[$0]) && ($0 == 0 || !undoing.contains(words[$0 - 1])) }
        // "Salt & pepper egg fried rice" is a packet's flavour.
        return isCooked || (words.contains("fried") && stillDry.union(["flavour", "instant"]).isDisjoint(with: words) && !Set(["pepper", "salt"]).isSubset(of: words))
    }

    private static func isFresh(_ words: [String]) -> Bool {
        !fresh.isDisjoint(with: words) && packs.union(stillDry).union(["instant"]).isDisjoint(with: words)
    }

    /// "Rice" or "basmati", but not "rice noodles" or "rice vinegar".
    private static func namesRice(_ words: [String]) -> Bool {
        words.indices.contains { riceNames.contains(words[$0]) && ($0 + 1 == words.count || !madeOfRice.contains(words[$0 + 1])) }
    }

    private static let dryAisles: Set<String> = ["Grains & Pasta", "Legumes & Pulses"]
    // Singular, all of them.
    private static let cooked: Set<String> = ["boiled", "cooked", "steamed"]
    private static let fresh: Set<String> = ["chilled", "fresh", "homemade"]
    /// Before a cooked word: "pre-cooked polenta" and "par-boiled rice" are sold dry.
    private static let undoing: Set<String> = ["be", "never", "not", "par", "part", "partially", "partly", "pre", "un"]
    private static let packs: Set<String> = ["can", "canned", "jar", "jarred", "packet", "pouch", "tin", "tinned"]
    /// Not cooked yet, or kept in the cupboard once it is.
    private static let stillDry: Set<String> = ["cereal", "cracker", "dried", "dry", "flour", "granola", "paper", "raw", "seasoning", "uncooked"]
    private static let riceNames: Set<String> = ["arborio", "basmati", "carnaroli", "jasmine", "rice"]
    private static let madeOfRice: Set<String> = [
        "bran", "cake", "cracker", "flour", "milk", "noodle", "oil", "paper", "pasta", "pudding", "sauce", "seasoning", "stick", "syrup", "tea", "vermicelli", "vinegar", "wine",
    ]
    private static let spelledApart = [
        (#"\bleft[\s-]over"#, "leftover"), (#"\b(?:home|hand)[\s-]?made\b|\bfreshly[\s-]made\b"#, "homemade"),
    ]
    /// Said anywhere on the line, these leave the plain name: another kind will do, or it isn't the chilled one.
    private static let otherKinds: Set<String> = ["dried", "dry", "frozen", "instant", "not", "or"]
    private static let joiners: Set<String> = ["and", "or", "with"]
    private static let pastaPieces: Set<String> = ["nest", "ribbon", "sheet"]
    /// Pasta sold both dry and chilled.
    private static let pastaNames: Set<String> = [
        "cannelloni", "fettuccine", "fusilli", "gnocchi", "lasagna", "lasagne", "linguine", "macaroni", "noodle", "orecchiette", "pappardelle", "pasta", "penne",
        "ramen", "ravioli", "rigatoni", "soba", "spaghetti", "tagliatelle", "tortellini", "udon",
    ]
    /// Pasta the aisles leave under Other once "fresh" or "leftover" is before it.
    private static let pasta: Set<String> = ["lasagne", "noodle", "pappardelle", "pasta", "tagliatelle"]
}
