import Foundation

/// A food named after an animal it isn't the meat of: "goat's cheese", "duck eggs", "lamb's lettuce", "beef tomatoes", "crab apples".
/// Filed by the animal they'd sit with the meat and get its days. For the aisle alone: what a diet allows is `DietaryInference`'s.
enum AnimalNamedFood {
    /// `line`, lowercased, without the animal where the food only bears its name: "duck eggs, beaten" → "eggs, beaten". A dish of the
    /// animal ("lamb lettuce wraps") keeps it, as the line must end at the food, or go on with a word that leaves it one.
    static func withoutAnimal(_ line: String) -> String {
        // Most lines name none of them: skip the regexes.
        guard animals.contains(where: line.contains) else { return line }
        return rules.reduce(line) { text, rule in
            text.replacingOccurrences(of: rule.pattern, with: rule.food, options: .regularExpression)
        }
    }

    private static let animals = ["goat", "duck", "quail", "goose", "turkey", "chicken", "lamb", "beef", "crab"]

    private static let owner = #"(?:['’]s|s['’]|s)"#
    /// "Minced beef tomatoes" has lost its comma, and a Scotch egg is in sausage meat.
    private static let notCooked = #"(?<!\b(?:braised|braising|cooked|corned|cubed|curried|diced|dressed|ground|lean|minced|pulled|roast|roasted|scotch|shredded|smoked|stewed|stewing)\s)\b"#
    /// A cooked or filled dish keeps less long than its cheese.
    private static let notADish = #"(?![^,;()]*\b(?:bake|burger|cake|croquette|curry|dip|flan|frittata|gratin|lasagne|masala|muffin|omelette|pasta|pastry|pie|pizza|quiche|ravioli|risotto|roll|salad|sandwich|sauce|souffl[eé]|soup|stew|tart|tartlet|tortellini|wrap)s?\b)"#
    private static let ends = #"(?=\s*(?:$|[,;()]))"#
    private static let endsOrIsCooked = #"(?=\s*(?:$|[,;()]|(?:at|beaten|boiled|separated)\b))"#
    private static let endsOrIsBesideAnother = #"(?=\s*(?:$|[,;()]|&|(?:and|or|plus)\b))"#

    private static let rules: [(pattern: String, food: String)] = [
        // The name the dairy's keywords know; "curd" alone has no aisle.
        (#"\bgoat\#(owner)?[\s-]+(?:milk[\s-]+)?(?:cheeses?|curds?)\b"# + notADish, "goat cheese"),
        // Said alone, or the fats' year would go to one the table doesn't date: "homemade goat's butter".
        (#"^((?:un)?salted\s+)?goat\#(owner)?[\s-]+(?:milk[\s-]+)?(butter)$"#, "$1$2"),
        (notCooked + #"(?:duck|quail|goose|turkey|chicken)\#(owner)?[\s-]+(eggs?(?:\s+(?:yolk|white)s?)?)"# + endsOrIsCooked, "$1"),
        (notCooked + #"lamb\#(owner)[\s-]+(?:leaf\s+)?(lettuces?)"# + endsOrIsBesideAnother, "$1"),
        (notCooked + #"lamb[\s-]+(lettuces?)"# + ends, "$1"),
        (notCooked + #"beef[\s-]+(tomato(?:es)?)"# + ends, "$1"),
        (notCooked + #"crab[\s-]+(apples?)"# + ends, "$1"),
    ]
}
