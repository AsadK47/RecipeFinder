import Foundation

/// A food named after an animal it isn't the meat of: "goat's cheese", "duck eggs", "lamb's lettuce", "beef tomatoes", "chicken seasoning".
/// Filed by the animal they'd sit with the meat and get its days. For the aisle and the days alone: what a diet allows is `DietaryInference`'s.
enum AnimalNamedFood {
    /// "Duck eggs, beaten" → "eggs, beaten", lowercased; any other line comes back as written. Every other word must say only how much, which
    /// size or how it's cut. The list is closed, as a word it doesn't know may be meat, a dish or a tin: "goat's cheese and pheasant",
    /// "lamb lettuce wraps", "canned quail eggs" and "skinless duck egg", which has lost its comma, keep the animal and its few days.
    static func withoutAnimal(_ line: String) -> String {
        let lowercased = line.lowercased()
        // Most lines name none of them: skip the regexes.
        guard let rule = rules.first(where: { lowercased.contains($0.word) && lowercased.range(of: $0.pattern, options: .regularExpression) != nil }),
              let name = lowercased.range(of: rule.pattern, options: .regularExpression) else { return line }
        let before = IngredientWordMatcher.words(in: String(lowercased[..<name.lowerBound]))
        let after = IngredientWordMatcher.words(in: String(lowercased[name.upperBound...]))
        guard before.allSatisfy({ isAmount($0) || rule.kinds.contains($0) }),
              after.allSatisfy({ isAmount($0) || rule.kinds.contains($0) || rule.notes.contains($0) }) else { return line }
        let food = lowercased[name].replacingOccurrences(of: rule.pattern, with: rule.food, options: .regularExpression)
        return lowercased.replacingCharacters(in: name, with: food)
    }

    private struct Rule {
        /// One every line it matches has, asked before the pattern.
        let word: String
        let pattern: String
        let food: String
        /// What may be said of it on either side.
        let kinds: Set<String>
        /// What may be said of it after its name alone.
        var notes = cuts
    }

    private static let owner = #"(?:"# + owned + ")?"
    private static let owned = #"(?:['’´`]s|s['’´`]|s)"#
    /// "Duck - eggs" is two foods.
    private static let gap = #"(?:\s+|-)"#

    private static let rules: [Rule] = [
        Rule(word: "goat", pattern: #"\bgoat"# + owner + gap + "(?:milk" + gap + #")?cheeses?\b"#, food: "goat cheese",
             kinds: ["aged", "creamy", "crumbled", "firm", "fresh", "hard", "log", "mature", "mild", "organic", "rind", "rindless", "ripe", "round", "rounds", "sliced", "soft", "young"]),
        // The name the dairy's keywords know, as "curd" alone has no aisle. "Hard" would date it as a hard cheese.
        Rule(word: "goat", pattern: #"\bgoat"# + owner + gap + "(?:milk" + gap + #")?curds?\b"#, food: "goat cheese", kinds: ["creamy", "fresh", "organic", "soft"]),
        // Said alone: beside another word it may be the meat, as in "goat butter masala".
        Rule(word: "goat", pattern: #"^((?:un)?salted\s+)?goat"# + owner + gap + "(?:milk" + gap + ")?butter$", food: "$1butter", kinds: []),
        // With "goat's" or "goat milk" it can't be the meat, however much is said.
        Rule(word: "goat", pattern: goatsMilk + #"butter\b"#, food: "butter", kinds: ["cold", "organic", "salted", "soft", "unsalted"],
             notes: cuts.union(["melted", "softened"])),
        Rule(word: "goat", pattern: goatsMilk + #"(brie|camembert|cheddar|cream|feta|gouda|halloumi|mozzarella)\b"#, food: "$1",
             kinds: ["aged", "fresh", "mature", "mild", "organic", "smoked"]),
        egg("duck"), egg("quail"), egg("goose"),
        Rule(word: "lamb", pattern: #"\blamb"# + owner + gap + #"(lettuces?)\b"#, food: "$1", kinds: ["baby", "fresh", "leaves", "organic"]),
        Rule(word: "beef", pattern: #"\bbeef"# + gap + #"(tomato(?:es)?)\b"#, food: "$1", kinds: ["fresh", "organic", "red", "ripe", "vine"]),
        Rule(word: "crab", pattern: #"\bcrab"# + gap + #"(apples?)\b"#, food: "$1", kinds: ["fresh", "organic", "ripe", "wild"]),
        Rule(word: "goose", pattern: #"\bgoose"# + gap + #"berr(y|ies)\b"#, food: "gooseberr$1", kinds: ["fresh", "green", "organic", "red", "ripe"]),
        // Names the peppers' keywords know.
        Rule(word: "horn", pattern: #"\bgoat"# + owner + gap + "horn" + gap + #"(peppers?)\b"#, food: "bullhorn $1",
             kinds: ["dried", "fresh", "green", "hot", "organic", "pickled", "red", "sweet", "yellow"]),
        Rule(word: "woods", pattern: #"\bchicken"# + gap + "of" + gap + "the" + gap + "woods(?:" + gap + #"mushrooms?)?\b"#, food: "mushrooms", kinds: mushrooms),
        Rule(word: "tail", pattern: #"\bturkey"# + gap + "tail" + gap + #"(mushrooms?)\b"#, food: "$1", kinds: mushrooms),
        // The spices' keywords know it by its kind, as "seasoning" alone has no aisle. Nobody slices one: "chicken seasoning, diced" has lost a comma.
        Rule(word: "seasoning", pattern: #"\b(?:beef|chicken|fish|lamb|pork|seafood|steak|turkey)"# + gap + #"seasoning\b"#, food: "jerk seasoning",
             kinds: ["bbq", "blend", "cajun", "fajita", "fried", "jerk", "mix", "organic", "roast", "sachet", "sachets", "spicy"],
             notes: ["extra", "optional", "plus", "taste", "to"]),
        // Said alone: "chicken salt and pepper" is the meat.
        Rule(word: "salt", pattern: #"^chicken\s+salt$"#, food: "salt", kinds: []),
    ]
    private static let mushrooms: Set<String> = ["dried", "fresh", "organic", "powder", "wild"]
    private static let goatsMilk = #"\bgoat(?:"# + owned + gap + "(?:milk" + gap + ")?|" + gap + "milk" + gap + ")"

    private static func egg(_ bird: String) -> Rule {
        Rule(word: bird, pattern: #"\b"# + bird + owner + gap + #"(eggs?(?:\s+(?:yolk|white)s?)?)\b"#, food: "$1",
             kinds: ["boiled", "free", "fresh", "hard", "organic", "range", "soft"])
    }

    /// After the name alone: "sliced beef tomatoes" may be two foods.
    private static let cuts: Set<String> = [
        "at", "beaten", "boiled", "chopped", "crumbled", "crumbles", "cubed", "cut", "diced", "drained", "finely", "halved", "into", "lightly",
        "optional", "peeled", "plus", "extra", "quartered", "removed", "rinsed", "room", "roughly", "separated", "serve", "slices", "sliced", "taste",
        "temperature", "thickly", "thinly", "to", "trimmed", "washed", "wedges", "whisked",
    ]
    private static let amounts: Set<String> = [
        "a", "bag", "bags", "box", "cup", "cups", "g", "kg", "large", "lb", "medium", "of", "oz", "pack", "packs", "small", "tbsp", "x",
    ]

    /// "2" and "200g", but not "200gprosciutto".
    private static func isAmount(_ word: String) -> Bool {
        let unit = String(word.drop(while: \.isNumber))
        return amounts.contains(unit) || unit.isEmpty || unit != word && ["cm", "ml", "mm"].contains(unit)
    }
}
