import Foundation

/// "Olive oil, salt and pepper" is one line in a recipe and three things to buy, "salt, paprika" two. A buy name keeps the first alone.
/// Closed on purpose: a word that isn't listed may be a food to buy, or make the rest its flavours ("salt, pepper and
/// lemon crisps"), so such a line stays as it was. For a recipe's lines alone: what's at home as "Butter, Garlic Powder &
/// Parsley" is one flavoured butter, and would hide the plain butter a plan needs.
enum SeasoningLine {
    /// A word before the first of a kind holds for those that follow: "dried basil, oregano and thyme". Paprika and turmeric are only
    /// sold ground, so they pass the word on and don't take it: "Ground Paprika" would list beside "Paprika".
    private enum Kind { case herb, spice, soldGround, other }
    private typealias Lead = (kind: Kind, word: String)

    private static let foods: [(phrase: [String], kind: Kind)] = {
        let listed: [(Kind, [String])] = [
            (.herb, ["oregano", "basil", "thyme", "rosemary", "sage", "parsley", "dill", "tarragon", "marjoram", "mint", "bay leaf", "bay leaves"]),
            (.spice, ["cumin", "cumin seeds", "cinnamon", "nutmeg", "cardamom", "allspice", "cloves", "coriander", "ginger"]),
            (.soldGround, ["paprika", "turmeric"]),
            (.other, ["salt", "pepper", "peppercorns", "coriander seeds", "fennel seeds", "mustard seeds", "cayenne",
                      "cayenne pepper", "garlic powder", "garlic granules", "onion powder", "onion granules", "mustard powder",
                      "chilli powder", "chili powder", "chilli flakes", "chili flakes", "red pepper flakes", "garlic salt",
                      "garam masala", "curry powder", "mixed herbs", "mixed spice", "italian seasoning", "msg",
                      "oil", "olive oil", "vegetable oil", "sunflower oil", "rapeseed oil", "canola oil", "sesame oil", "butter",
                      "sugar", "brown sugar", "caster sugar", "soy sauce", "lemon juice", "lime juice"]),
        ]
        // Longest first, so "garlic salt" isn't salt.
        return listed.flatMap { kind, names in names.map { (IngredientWordMatcher.words(in: $0), kind) } }
            .sorted { $0.0.count > $1.0.count }
    }()
    /// Which of the food it is or how it's cut; kept, for the buy name to read as it does in a line alone.
    private static let describingWords: Set<String> = [
        dried, ground, "fresh", "freshly", "finely", "roughly", "chopped", "crushed", "smoked", "sweet", "hot", "mild", "extra", "virgin",
        "light", "dark", "soft", "granulated", "white", "unsalted", "salted", "melted", "toasted",
    ]
    private static let dried = "dried", ground = "ground"
    /// A note between commas on the food before it ("black pepper, freshly ground"). Not "dried" or "ground" alone: they say which to buy.
    private static let noteWords: Set<String> = ["freshly", "cracked", "milled", "crushed", "coarsely", "finely", "roughly", "chopped", "melted"]
    private static let joiners: Set<String> = ["and", "plus"]

    /// What `written` names to buy when it's salt and pepper, or other seasonings and nothing else; nil for anything else.
    static func names(in written: String) -> [String]? {
        SaltAndPepper.names(in: written) ?? seasonings(in: written)?.compactMap(listedName)
    }

    private static func listedName(_ food: String) -> String? {
        RecipeShoppingList.item(from: Ingredient(baseQuantity: 0, unit: "", name: food))?.name
    }

    /// Each food by its own words ("light soy sauce"): three or more, or two with a comma between them; nil for any other line.
    static func seasonings(in written: String) -> [String]? {
        // First, because every food comes through here and few name several.
        let lowercased = written.lowercased()
        guard lowercased.contains(where: ",;&+".contains) || joiners.contains(where: { lowercased.contains(" \($0) ") }) else { return nil }
        let unnoted = SaltAndPepper.withoutUse(lowercased)
        let line = unnoted.replacingOccurrences(of: "[,;&+]", with: " and ", options: .regularExpression)
        // A slash is "or" as often as "and".
        guard line.range(of: #"[a-z)]\s*/"#, options: .regularExpression) == nil else { return nil }
        let parts = IngredientWordMatcher.words(in: line).split { joiners.contains($0) }.map { Array($0) }
        guard parts.count > 1 else { return nil }

        var names: Set<String> = [], seasonings: [String] = []
        var lead: Lead?
        for part in parts where !noteWords.isSuperset(of: part) && part != ["freshly", ground] {
            guard let food = food(in: part, after: lead), let name = listedName(food.written) else { return nil }
            lead = food.lead ?? lead
            if names.insert(name).inserted { seasonings.append(food.written) }
        }
        return seasonings.count > 2 || (seasonings.count == 2 && areApart(seasonings, in: unnoted)) ? seasonings : nil
    }

    /// Whether two foods are two things to buy. Joined by "and" alone they may be the flavours of one, and a buy name keeps both; one that
    /// holds all the other's words says which to buy ("oil, vegetable oil").
    private static func areApart(_ two: [String], in line: String) -> Bool {
        let opening = line.prefix { !",;".contains($0) }
        let words = two.map { Set(IngredientWordMatcher.words(in: $0.lowercased())) }
        return opening.count < line.count && !opening.contains(where: "&+".contains)
            && joiners.isDisjoint(with: IngredientWordMatcher.words(in: String(opening)))
            && !words[0].isSubset(of: words[1]) && !words[1].isSubset(of: words[0])
    }

    private static func food(in part: [String], after lead: Lead?) -> (written: String, lead: Lead?)? {
        for (phrase, kind) in foods {
            guard let start = part.indices.first(where: { Array(part[$0...].prefix(phrase.count)) == phrase }) else { continue }
            let others = Array(part[..<start] + part[(start + phrase.count)...])
            if phrase == ["salt"] {
                guard SaltAndPepper.isSalt(others) else { return nil }
                return ("Salt", nil)
            }
            if phrase == ["pepper"] || phrase == ["peppercorns"] {
                guard let name = SaltAndPepper.pepper(phrase[0], described: others) else { return nil }
                return (name, nil)
            }
            guard SaltAndPepper.isSeasoning(others[...], described: describingWords, mayCount: false), !others.contains(where: isWeight) else { return nil }
            // After the food it may be of them all: "basil, oregano and thyme (dried)".
            guard !part[start...].contains(dried) else { return nil }
            var words = part.filter { describingWords.contains($0) || phrase.contains($0) }
            var word = [dried, ground, "fresh"].first(where: others.contains)
            if word == nil, let lead, lead.kind == kind {
                word = lead.word
                words.insert(lead.word, at: 0)
            }
            // Fresh ginger is a root to buy, not a seasoning.
            guard phrase != ["ginger"] || word == ground else { return nil }
            return (words.joined(separator: " "), kind == .other ? nil : word.map { (kind == .soldGround ? .spice : kind, $0) })
        }
        return nil
    }

    /// "100g", more than one of it to buy, unlike "1tsp".
    private static func isWeight(_ word: String) -> Bool {
        guard word.first?.isNumber == true else { return false }
        return !["", "tsp", "tbsp"].contains(String(word.drop { !$0.isLetter }))
    }
}
