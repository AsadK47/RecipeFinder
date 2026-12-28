import Foundation

/// "Olive oil, salt and pepper" is one line in a recipe and three things to buy. A buy name keeps the first alone.
/// Closed on purpose: a word that isn't listed may be a food to buy, or make the rest its flavours ("salt, pepper and
/// lemon crisps"), so such a line stays as it was.
enum SeasoningLine {
    /// A word before the first of a kind holds for those that follow: "dried basil, oregano and thyme". Paprika and turmeric are only
    /// sold ground, so they're no spice here: "Ground Paprika" would list beside "Paprika".
    private enum Kind { case herb, spice, other }
    private typealias Lead = (kind: Kind, word: String)

    private static let foods: [(phrase: [String], kind: Kind)] = {
        let listed: [(Kind, [String])] = [
            (.herb, ["oregano", "basil", "thyme", "rosemary", "sage", "parsley", "dill", "tarragon", "marjoram", "mint"]),
            (.spice, ["cumin", "cumin seeds", "cinnamon", "nutmeg", "cardamom", "allspice", "cloves", "coriander", "ginger",
                      "coriander seeds", "fennel seeds", "mustard seeds"]),
            (.other, ["salt", "pepper", "peppercorns", "paprika", "turmeric", "cayenne", "cayenne pepper", "garlic powder", "garlic granules", "onion powder", "onion granules",
                      "mustard powder", "chilli powder", "chili powder", "chilli flakes", "chili flakes", "red pepper flakes", "garlic salt",
                      "garam masala", "curry powder", "mixed herbs", "mixed spice", "italian seasoning", "bay leaf", "bay leaves", "msg",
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
    /// A note between commas on the food before it ("black pepper, freshly ground"). Not "dried": it may be of them all.
    private static let noteWords: Set<String> = ["freshly", ground, "cracked", "milled", "crushed", "coarsely", "finely", "roughly", "chopped", "melted"]
    private static let joiners: Set<String> = ["and", "plus"]

    /// What `written` names to buy when it's salt and pepper, or three seasonings or more and nothing else; nil for anything else.
    static func names(in written: String) -> [String]? {
        SaltAndPepper.names(in: written) ?? seasonings(in: written)
    }

    /// The foods `name` stands for at home or on the list: a "Salt And Pepper" row from before they were listed apart is both.
    static func foods(in name: String) -> [String] { names(in: name) ?? [name] }

    private static func seasonings(in written: String) -> [String]? {
        // First, because every food comes through here and few name three.
        guard written.contains(where: ",;&+".contains) || written.localizedCaseInsensitiveContains(" and ") else { return nil }
        let line = SaltAndPepper.withoutUse(written.lowercased())
            .replacingOccurrences(of: "[,;&+]", with: " and ", options: .regularExpression)
        // A slash is "or" as often as "and".
        guard line.range(of: #"[a-z)]\s*/"#, options: .regularExpression) == nil else { return nil }
        let parts = IngredientWordMatcher.words(in: line).split { joiners.contains($0) }.map { Array($0) }
        guard parts.count > 2 else { return nil }

        var names: [String] = []
        var lead: Lead?
        for part in parts where !noteWords.isSuperset(of: part) {
            guard let food = food(in: part, after: lead) else { return nil }
            lead = food.lead
            if !names.contains(food.name) { names.append(food.name) }
        }
        return names.count > 2 ? names : nil
    }

    private static func food(in part: [String], after lead: Lead?) -> (name: String, lead: Lead?)? {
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
            var words = part.filter { describingWords.contains($0) || phrase.contains($0) }
            var word = [dried, ground, "fresh"].first(where: others.contains)
            if word == nil, let lead, lead.kind == kind, kind != .other {
                word = lead.word
                words.insert(lead.word, at: 0)
            }
            // Fresh ginger is a root to buy, not a seasoning.
            guard phrase != ["ginger"] || word == ground else { return nil }
            guard let name = RecipeShoppingList.item(from: Ingredient(baseQuantity: 0, unit: "", name: words.joined(separator: " ")))?.name else { return nil }
            return (name, word.map { (kind, $0) })
        }
        return nil
    }

    /// "100g", more than one of it to buy, unlike "1tsp".
    private static func isWeight(_ word: String) -> Bool {
        guard word.first?.isNumber == true else { return false }
        return !["", "tsp", "tbsp"].contains(String(word.drop { !$0.isLetter }))
    }
}
