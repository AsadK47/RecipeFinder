import Foundation

/// Fruit and vegetables cooked down to keep in a jar: "strawberry jam", "mango chutney", "lemon curd", "apple butter". They
/// file with the sauces and keep for months, where the fruit alone keeps for days. Every list is closed, because a wrong long
/// date is the danger: "homemade strawberry jam", "coconut chutney" and "strawberries and raspberry jam" aren't one.
enum FruitPreserve: String {
    case jam, chutney, curd, butter

    /// The shelf-life table's name for it: curd and fruit butter have no row there, so they take jam's, the shorter one.
    var shelfLifeName: String { self == .chutney ? "chutney" : "jam" }

    /// The preserves `line` names ("apricot jam or marmalade"); empty when any part of it may be another food.
    static func named(in line: String) -> Set<FruitPreserve> {
        let whole = CategoryClassifier.withoutNotes(line.lowercased())
        let clause = CategoryClassifier.foodClause(of: line.lowercased())
        let note = IngredientWordMatcher.words(in: String(whole.dropFirst(clause.count)))
        guard freshWords.isDisjoint(with: note), CategoryClassifier.mostSpecificCategory(in: note) == nil else { return [] }

        let parts = clause.replacingOccurrences(of: #"[&+/;]|\b(?:and|or)\b"#, with: "\n", options: .regularExpression)
            .components(separatedBy: "\n").map { IngredientWordMatcher.words(in: $0) }
        guard let last = parts.last?.last, var kind = kinds[last] else { return [] }

        // Read backwards: a part with no preserve of its own flavours the one after it ("lemon and lime curd").
        var found: Set<FruitPreserve> = []
        var flavours: Set<String> = []
        var isShared = false
        for part in parts.reversed() {
            let ownKind = part.last.flatMap { kinds[$0] }
            if let ownKind {
                guard found.isEmpty || kind.isFlavoured(by: flavours) else { return [] }
                kind = ownKind
                flavours = []
                isShared = false
            } else {
                isShared = true
            }
            let words = (ownKind == nil ? part : Array(part.dropLast())).filter { !describingWords.contains($0) }
            // "Strawberries and raspberry jam" is two foods, and so is "lemon and marmalade".
            let singulars = words.map(EnglishPlural.singular)
            guard !part.isEmpty, singulars.allSatisfy(kind.allows),
                  !isShared || (singulars == words && !flavours.isEmpty) else { return [] }
            flavours.formUnion(singulars)
            found.insert(kind)
        }
        return kind.isFlavoured(by: flavours) ? found : []
    }

    private func allows(_ flavour: String) -> Bool {
        switch self {
        case .jam, .chutney: Self.fruit.contains(flavour) || Self.vegetables.contains(flavour) || Self.accents.contains(flavour)
        case .curd: Self.curdFruit.contains(flavour)
        case .butter: Self.butterFruit.contains(flavour)
        }
    }

    /// Plain jam and chutney are bought as they are, but "curd" and "butter" are dairy until a fruit is named, and a chutney
    /// of ginger or garlic alone may be a fresh one.
    private func isFlavoured(by flavours: Set<String>) -> Bool {
        switch self {
        case .jam: true
        case .chutney: flavours.isEmpty || !flavours.isSubset(of: Self.accents)
        case .curd, .butter: !flavours.isEmpty
        }
    }

    private static let kinds: [String: FruitPreserve] = [
        "jam": .jam, "jams": .jam, "marmalade": .jam, "marmalades": .jam, "conserve": .jam, "preserve": .jam, "preserves": .jam,
        "chutney": .chutney, "chutneys": .chutney, "curd": .curd, "butter": .butter,
    ]

    /// Not coconut, avocado or cucumber, whose chutney is made fresh.
    private static let fruit: Set<String> = [
        "apple", "apricot", "berry", "blackberry", "blackcurrant", "blueberry", "cherry", "clementine", "cranberry", "damson",
        "date", "elderberry", "fig", "fruit", "gooseberry", "grape", "grapefruit", "greengage", "lemon", "lime", "loganberry",
        "mandarin", "mango", "orange", "passion", "peach", "pear", "pineapple", "plum", "quince", "raspberry", "redcurrant",
        "rhubarb", "strawberry", "tamarind", "tangerine",
    ]
    private static let vegetables: Set<String> = ["beetroot", "carrot", "marrow", "onion", "pumpkin", "shallot", "squash", "tomato"]
    private static let accents: Set<String> = ["chili", "chilli", "garlic", "ginger", "pepper"]
    /// Not mango or banana: beside those, Indian recipes mean curd, the yoghurt.
    private static let curdFruit: Set<String> = [
        "blackcurrant", "citrus", "clementine", "fruit", "gooseberry", "grapefruit", "lemon", "lime", "orange", "passion",
        "raspberry", "rhubarb",
    ]
    /// Not lemon or lime: that butter is dairy.
    private static let butterFruit: Set<String> = ["apple", "apricot", "peach", "pear", "plum", "pumpkin", "quince"]

    /// Words that leave it a jar from the shop. "Green" and "red" name no flavour, so "green chutney" is still the herbs'.
    private static let describingWords: Set<String> = [
        "a", "of", "jar", "good", "best", "quality", "organic", "smooth", "chunky", "seedless", "thick", "thin", "fine", "coarse",
        "cut", "shredded", "sweet", "hot", "spicy", "spiced", "sticky", "dark", "bitter", "seville", "morello", "wild", "sour",
        "mixed", "red", "black", "green", "caramelised", "caramelized",
    ]
    private static let freshWords: Set<String> = ["fresh", "freshly", "homemade", "home", "made", "leftover"]
}
