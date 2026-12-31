import Foundation

/// The aisle of a common food no keyword names: "Ginger", "Chana Dal", "Dark Chocolate". Matched on the whole name, because as a
/// keyword each would claim food it only flavours: "ginger biscuits" and "chocolate mousse" keep for days, not a year.
enum PlainFoodAisle {
    /// nil unless `words` name one of the foods and nothing else but its amount.
    static func aisle(of words: [String]) -> String? {
        if namesChocolate(words) { return "Baking Supplies" }
        // Listed by `NoLongerDry.freshPastaName`: "Fresh Tagliatelle" is on the pasta shelf's row too.
        let isFreshPasta = words.first == "fresh" && NoLongerDry.namesPasta(words.joined(separator: " "))
        return aisles[food(in: isFreshPasta ? Array(words.dropFirst()) : words)]
    }

    /// The shelf-life table's name for a food its own words would date wrongly; nil for any other.
    static func shelfLifeName(of name: String) -> String? {
        let food = food(in: IngredientWordMatcher.words(in: name))
        if food == ginger || food == "root ginger" { return ginger }
        return namesChocolate(in: name) ? chocolate : nil
    }

    /// Whether `line`'s food is chocolate of any kind, cut or shape and nothing else: "milk chocolate bar", "chocolate chips or chunks". Its
    /// notes and signs are read as such, or "milk, chocolate" and "milk/chocolate" would keep fresh milk for a year.
    static func namesChocolate(in line: String) -> Bool {
        let clause = CategoryClassifier.foodClause(of: line.lowercased()).replacingOccurrences(of: SoldInTins.andSigns + #"|\s[-–—]\s"#, with: " and ", options: .regularExpression)
        return namesChocolate(IngredientWordMatcher.words(in: clause))
    }

    private static func namesChocolate(_ words: [String]) -> Bool {
        let named = singularWords(words)
        guard let last = named.lastIndex(of: chocolate), named[(last + 1)...].allSatisfy(chocolateShapes.contains) else { return false }
        return named[..<last].indices.allSatisfy { index in
            let word = named[index]
            if word == "milk" { return isMilkChocolate(named, at: index) }
            return word == chocolate || chocolateKinds.contains(word) || chocolateShapes.contains(word)
        }
    }

    /// "Milk chocolate" and "milk or dark chocolate", but not the drink of "chocolate milk", "milk or grated chocolate" or "milk and dark chocolate".
    private static func isMilkChocolate(_ named: [String], at index: Int) -> Bool {
        if index > 0, named[index - 1] == chocolate { return false }
        guard joins.contains(named[index + 1]) else { return true }
        return named[index + 1] == "or" && chocolateKinds.contains(named[index + 2])
    }

    private static func singularWords(_ words: [String]) -> [String] {
        words.filter { !$0.contains(where: \.isNumber) }.map(EnglishPlural.singular)
    }

    /// Ginger alone is measured by the piece here: a piece of most fresh food is cut, and keeps less long than the whole.
    private static func food(in words: [String]) -> String {
        let named = singularWords(words)
        let unmeasured = named.filter { !gingerMeasures.contains($0) }
        return (unmeasured == [ginger] ? unmeasured : named).joined(separator: " ")
    }

    private static let ginger = "ginger"
    private static let chocolate = "chocolate"
    private static let joins: Set<String> = ["and", "or"]
    /// Singular. What may come before "chocolate".
    private static let chocolateKinds: Set<String> = [
        "baking", "belgian", "bittersweet", "cooking", "couverture", "dairy", "dark", "extra", "free", "gluten", "good", "organic", "plain", "quality",
        "semi", "semisweet", "sweet", "swiss", "unsweetened", "vegan", "white",
    ]
    /// Singular. Cuts and shapes, before it or after, with the words that join them.
    private static let chocolateShapes: Set<String> = joins.union([
        "bar", "block", "button", "chip", "chopped", "chunk", "coarsely", "drop", "finely", "grated", "melted", "mini", "morsel", "of", "piece",
        "roughly", "shaved", "shaving", "sprinkle", "square",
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
