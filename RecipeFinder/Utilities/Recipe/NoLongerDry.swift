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
        if isCooked, namesRice(words) { return 1 }
        // Tofu is filed with the pulses but chilled already, and has its own date.
        guard !CategoryClassifier.namesTofu(CategoryClassifier.namingBeanCurdTofu(name).nameKey) else { return nil }
        guard dryAisles.contains(category) || (category == "Other" && !pasta.isDisjoint(with: words)) else { return nil }
        // FoodKeeper's cooked pasta, 3 to 5 days.
        return isCooked || isFresh(words) ? 3 : nil
    }

    /// Singular. What "for" introduces is another dish: "rice for egg fried rice".
    private static func ownWords(of name: String) -> [String] {
        Array(IngredientWordMatcher.words(in: name.lowercased()).map(EnglishPlural.singular).prefix { $0 != "for" })
    }

    private static func isCooked(_ words: [String]) -> Bool {
        if words.contains("leftover") { return true }
        guard packs.isDisjoint(with: words) else { return false }
        let isCooked = words.indices.contains { cooked.contains(words[$0]) && ($0 == 0 || !undoing.contains(words[$0 - 1])) }
        return isCooked || (words.contains("fried") && driedWords.union(notFriedByTheCook).isDisjoint(with: words))
    }

    private static func isFresh(_ words: [String]) -> Bool {
        !fresh.isDisjoint(with: words) && packs.union(driedWords).union(keepsWhenFresh).isDisjoint(with: words)
    }

    /// "Rice", but not "rice noodles" or "rice cakes".
    private static func namesRice(_ words: [String]) -> Bool {
        words.indices.contains { words[$0] == "rice" && ($0 + 1 == words.count || !madeOfRice.contains(words[$0 + 1])) }
    }

    private static let dryAisles: Set<String> = ["Grains & Pasta", "Legumes & Pulses"]
    // Singular, all of them.
    private static let cooked: Set<String> = ["boiled", "cooked", "steamed"]
    private static let fresh: Set<String> = ["chilled", "fresh", "homemade"]
    /// Before a cooked word: "pre-cooked polenta" and "par-boiled rice" are sold dry.
    private static let undoing: Set<String> = ["not", "par", "part", "pre", "un"]
    private static let packs: Set<String> = ["can", "canned", "jar", "jarred", "packet", "pouch", "tin", "tinned"]
    private static let driedWords: Set<String> = ["dried", "dry", "instant"]
    /// "Salt & pepper egg fried rice" is a packet's flavour, and "fried gram" a dry pulse.
    private static let notFriedByTheCook: Set<String> = ["flavour", "gram", "pepper", "salt"]
    private static let keepsWhenFresh: Set<String> = ["cereal", "flour", "granola", "muesli"]
    private static let madeOfRice: Set<String> = ["cake", "cracker", "flour", "noodle", "paper", "pasta", "pudding", "stick", "vermicelli"]
    /// Pasta the aisles leave under Other once "fresh" or "leftover" is before it.
    private static let pasta: Set<String> = ["lasagne", "noodle", "pappardelle", "pasta", "tagliatelle"]
}
