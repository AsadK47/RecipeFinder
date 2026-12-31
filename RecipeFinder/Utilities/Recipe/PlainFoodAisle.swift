import Foundation

/// The aisle of a common food no keyword names: "Ginger", "Chana Dal", "Dark Chocolate". Matched on the whole name, because as a
/// keyword each would claim food it only flavours: "ginger biscuits" and "chocolate mousse" keep for days, not a year.
enum PlainFoodAisle {
    /// nil unless `words` name one of the foods and nothing else but its amount.
    static func aisle(of words: [String]) -> String? { namesChocolate(words) ? "Baking Supplies" : aisles[food(in: words)] }

    /// The shelf-life table's name for a food its own words would date wrongly; nil for any other.
    static func shelfLifeName(of words: [String]) -> String? {
        let food = food(in: words)
        if food == ginger || food == "root ginger" { return ginger }
        return namesChocolate(words) ? chocolate : nil
    }

    /// Whether `words` name chocolate of any kind, cut or shape and nothing else: "milk chocolate bar", "chocolate chips or chunks". Not
    /// "chocolate milk", nor "milk or chocolate", where the milk is the drink.
    static func namesChocolate(_ words: [String]) -> Bool {
        let named = words.filter { !$0.contains(where: \.isNumber) }.map(EnglishPlural.singular)
        guard let last = named.lastIndex(of: chocolate), named[(last + 1)...].allSatisfy(chocolateShapes.contains) else { return false }
        return named[..<last].indices.allSatisfy { index in
            guard named[index] == "milk" else { return named[index] == chocolate || chocolateKinds.contains(named[index]) || chocolateShapes.contains(named[index]) }
            // "Milk or dark chocolate" is milk chocolate; "milk or chocolate" and "dark chocolate milk" aren't.
            let isDrink = joins.contains(named[index + 1]) && named[index + 2] == chocolate
            return !isDrink && !named[..<index].contains(chocolate)
        }
    }

    /// Ginger alone is measured by the piece here: a piece of most fresh food is cut, and keeps less long than the whole.
    private static func food(in words: [String]) -> String {
        let named = words.filter { !$0.contains(where: \.isNumber) }.map(EnglishPlural.singular)
        let unmeasured = named.filter { !gingerMeasures.contains($0) }
        return (unmeasured == [ginger] ? unmeasured : named).joined(separator: " ")
    }

    private static let ginger = "ginger"
    private static let chocolate = "chocolate"
    private static let joins: Set<String> = ["and", "or"]
    /// Singular. What may come before "chocolate".
    private static let chocolateKinds: Set<String> = [
        "baking", "bittersweet", "cooking", "dairy", "dark", "free", "good", "plain", "quality", "ruby", "semi", "semisweet", "sweet", "unsweetened",
        "vegan", "white",
    ]
    /// Singular. Cuts and shapes, before it or after, with the words that join two of them.
    private static let chocolateShapes: Set<String> = joins.union([
        "bar", "block", "button", "chip", "chopped", "chunk", "curl", "flake", "grated", "melted", "mini", "piece", "shaved", "shaving", "sprinkle",
        "square",
    ])
    /// Singular. The rest of "thumb-sized piece of ginger" or "2 cm piece ginger".
    private static let gingerMeasures: Set<String> = ["cm", "inch", "knob", "of", "piece", "sized", "thumb"]

    /// Singular. A food whose list name may have lost the word that says it keeps for days ("fresh mixed herbs", "homemade
    /// salsa") or that it's a tin ("sweetcorn", "jackfruit") is left out. A cooked dal lists as the dry one,
    /// as cooked lentils do.
    private static let aisles: [String: String] = {
        let foods: [String: [String]] = [
            "Herbs & Fresh Spices": ["ginger", "pandan leaf", "root ginger"],
            "Dried Spices & Seasonings": [
                "all purpose seasoning", "amchoor", "amchoor powder", "amchur", "amchur powder", "asafoetida", "carom seed", "chaat masala",
                "creole seasoning", "dried ginger", "fajita seasoning", "fajita spice", "five spice", "five spice powder", "ground ginger",
                "jollof seasoning", "kalonji", "kasuri methi", "meat masala", "peri peri seasoning",
            ],
            "Legumes & Pulses": [
                "chana daal", "chana dal", "maash dal", "masoor daal", "masoor dal", "moong daal", "moong dal", "mung dal", "split chana dal", "split moong dal",
                "toor dal", "urad dal", "whole skinless urad dal",
            ],
            "Baking Supplies": [
                "cacao powder", "cornflour", "tapioca pearl", "tapioca starch", "vanilla", "vanilla essence", "vanilla flavouring", "wheat starch",
            ],
            "Grains & Pasta": [
                "besan", "breadcrumb", "cornflake", "dry breadcrumb", "golden breadcrumb", "joshinko", "lasagne", "lasagne sheet", "maida", "mochiko", "panko", "panko breadcrumb",
                "pappardelle", "shiratamako", "tagliatelle", "thick poha", "white breadcrumb",
            ],
            "Nuts & Seeds": ["flaxseed", "ground flaxseed", "mixed nut", "mixed seed"],
            "Sauces & Condiments": ["doubanjiang", "mirin"],
            "Beverages": ["espresso powder", "instant espresso", "instant espresso powder", "matcha", "matcha powder"],
            "Produce": ["berry", "bhindi", "lauki", "leafy green", "mixed berry", "rutabaga", "swede"],
            "Meat": ["ground meat", "stew meat"],
        ]
        var map: [String: String] = [:]
        for (aisle, names) in foods { for name in names { map[name] = aisle } }
        return map
    }()
}
