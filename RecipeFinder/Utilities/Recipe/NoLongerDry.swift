import Foundation

/// Rice, pasta, noodles, grains and pulses whose name says they're cooked or fresh: "Leftover Rice", "Cooked Lentils", "Fresh Egg
/// Noodles". They're filed with the dry food, and would keep its months.
enum NoLongerDry {
    /// The most days `name` keeps in the fridge; nil for dry food, packed food that isn't fresh, and for food from another aisle.
    static func daysAtMost(name: String, category: String) -> Int? {
        guard category != "Canned & Jarred" else { return nil }
        let words = ownWords(of: name)
        let isCooked = isCooked(words)
        // FSA: cooked rice for no more than a day (food.gov.uk, "Student guide to food safety and hygiene"). In any aisle: "egg fried rice" is filed with the eggs.
        if namesRice(words), isCooked || (dryAisles.contains(category) && isFresh(words)) { return 1 }
        // Tofu is filed with the pulses but chilled already, and has its own date.
        guard !CategoryClassifier.namesTofu(CategoryClassifier.namingBeanCurdTofu(name).nameKey) else { return nil }
        guard dryAisles.contains(category) || (category == "Other" && !pastaNames.isDisjoint(with: words)) else { return nil }
        // FoodKeeper's cooked pasta, 3 to 5 days.
        return isCooked || isFresh(words) ? 3 : nil
    }

    /// "Fresh Egg Noodles" for "fresh egg noodles" and "egg noodles, fresh", whose `plainName` is the dry pack; nil for any other food, or
    /// when dried will do ("fresh or dried noodles").
    static func freshPastaName(of ingredient: Ingredient, plainName: String) -> String? {
        let parts = ingredient.name.split { ",()".contains($0) }.map { IngredientWordMatcher.words(in: String($0)) }
        guard namesPasta(ingredient.name), !parts.contains(where: offersAnotherKind),
              namesFreshPasta(ingredient.name) || parts.dropFirst().contains(where: saysOnlyFresh),
              !IngredientWordMatcher.words(in: plainName.lowercased()).prefix(while: { $0 != "or" }).contains("fresh") else { return nil }
        return "Fresh \(plainName)"
    }

    /// "Or 100g dried" and "use dried if you can't find it", but not "not dried" or "patted dry".
    private static func offersAnotherKind(_ part: [String]) -> Bool {
        part.first == "or" || (part.contains("or") && offersDryPack(part.map(EnglishPlural.singular))) || part.indices.contains { index in
            guard otherKinds.contains(part[index]) else { return false }
            // "Not dried or frozen" is neither.
            let before = part[..<index].last { !otherKinds.contains($0) && $0 != "or" }
            return !["never", "not", "patted"].contains(before)
        }
    }

    /// "Fresh" and "fresh not dried", but not "not fresh" or "fresh basil".
    private static func saysOnlyFresh(_ part: [String]) -> Bool {
        guard let index = part.firstIndex(of: "fresh"), index == 0 || part[index - 1] != "not" else { return false }
        return otherKinds.union(["but", "fresh", "never", "not", "or"]).isSuperset(of: part)
    }

    /// "Packet or fresh noodles" and "lentil pouch with fresh tomato", whose packet isn't the fresh food; "fresh packet noodles" are.
    private static func offersDryPack(_ words: [String]) -> Bool {
        guard !chilledPacks.isDisjoint(with: words) else { return false }
        return !joiners.isDisjoint(with: words) || words.split(separator: "or").contains { !chilledPacks.isDisjoint(with: $0) && fresh.isDisjoint(with: $0) }
    }

    /// "Fresh egg pasta", said before the comma, and of the first of "fresh tagliatelle or pappardelle": "egg noodles or fresh udon" may be the dry pack.
    static func namesFreshPasta(_ line: String) -> Bool {
        namesPasta(line) && IngredientWordMatcher.words(in: line.lowercased().prefix { !",(".contains($0) }.description).prefix { $0 != "or" }.contains("fresh")
    }

    /// Whether the food `line` opens with is pasta or noodles alone, or a choice of them: not "spinach and pasta", whose "fresh" may be the spinach's, nor "prawns for the noodles".
    static func namesPasta(_ line: String) -> Bool {
        let food = line.lowercased().prefix { !",(".contains($0) }
        guard !food.contains(where: { "&+/".contains($0) }) else { return false }
        let words = IngredientWordMatcher.words(in: String(food)).map(EnglishPlural.singular).prefix { !useOpeners.contains($0) }
        return joiners.union(vegetables).isDisjoint(with: words) && words.split(separator: "or", omittingEmptySubsequences: false).allSatisfy { choice in
            choice.last { !pastaPieces.contains($0) }.map(pastaNames.contains) == true
        }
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
        // "Fresh raw noodles" are only not cooked yet, but raw rice is the dry one.
        let dry = namesRice(words) ? stillDry : stillDry.subtracting(["raw", "uncooked"])
        // A fresh packet is the chilled one, but nothing in a tin is fresh.
        return !fresh.isDisjoint(with: words) && !offersDryPack(words) && packs.subtracting(chilledPacks).union(dry).union(["instant"]).isDisjoint(with: words)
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
    /// Fresh pasta is sold in these too.
    private static let chilledPacks: Set<String> = ["packet", "pouch"]
    /// Not cooked yet, or kept in the cupboard once it is.
    private static let stillDry: Set<String> = ["cereal", "cracker", "dried", "dry", "flour", "granola", "paper", "raw", "seasoning", "uncooked"]
    private static let riceNames: Set<String> = ["arborio", "basmati", "carnaroli", "jasmine", "rice"]
    private static let madeOfRice: Set<String> = [
        "bran", "cake", "cracker", "flour", "milk", "noodle", "oil", "paper", "pasta", "pudding", "sauce", "seasoning", "stick", "syrup", "tea", "vermicelli", "vinegar", "wine",
    ]
    private static let spelledApart = [
        (#"\bleft[\s-]over"#, "leftover"), (#"\b(?:home|hand)[\s-]?made\b|\bfreshly[\s-]made\b"#, "homemade"),
    ]
    private static let otherKinds: Set<String> = ["dried", "dry", "frozen", "instant"]
    private static let joiners: Set<String> = ["and", "with"]
    private static let pastaPieces: Set<String> = ["nest", "packet", "pouch", "ribbon", "rigate", "shape", "sheet", "shell", "tube"]
    /// What comes after is another dish or a condition: "fresh pasta if possible".
    private static let useOpeners: Set<String> = ["for", "if", "in", "on", "to"]
    /// Cut into noodles, and fresh already.
    private static let vegetables: Set<String> = ["carrot", "courgette", "cucumber", "squash", "zucchini"]
    /// Sold both dry and chilled. The aisles leave some under Other once "leftover" is before them.
    private static let pastaNames: Set<String> = [
        "bucatini", "cannelloni", "conchiglie", "farfalle", "fettuccine", "fettuccini", "fettucine", "fusilli", "gnocchi", "lasagna", "lasagne", "linguine", "linguini", "macaroni", "noodle", "orecchiette", "orzo", "pappardelle", "pasta", "penne",
        "ramen", "ravioli", "rigatoni", "soba", "spaghetti", "tagliatelle", "tagliolini", "tortellini", "tortelloni", "trofie", "udon", "vermicelli",
    ]
}
