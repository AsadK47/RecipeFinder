import Foundation

/// Food made to keep in a jar and named for its fruit, vegetable or herb: "strawberry jam", "mango chutney", "lemon curd", "apple
/// butter", "basil pesto", "tomato and basil passata", "tomato purée", "redcurrant jelly", "jar of salsa". They file with the sauces and keep for months, where the fruit alone keeps for days. Every list is closed, because a wrong long
/// date is the danger: "homemade strawberry jam", "coconut chutney" and "strawberries and raspberry jam" aren't one.
enum JarredPreserve {
    case jam, jelly, chutney, curd, butter, pesto, passata, puree, salsa, pickle, mincemeat

    /// The shelf-life table's name for it: curd and fruit butter have no row there, so they take jam's, the shorter one, as jelly and mincemeat do.
    var shelfLifeName: String {
        switch self {
        case .jam, .jelly, .curd, .butter, .mincemeat: "jam"
        case .chutney: "chutney"
        case .pesto: "jarred pesto"
        case .passata: "passata"
        case .puree: "tomato puree"
        // Plain "salsa" is the fresh one's four days.
        case .salsa: "jar salsa"
        case .pickle: "pickles"
        }
    }

    /// Fresh salsa, a cook's own pickles and minced beef go by the same names, so only a line that says "jar" is the shop's.
    private var needsItsJar: Bool { [.salsa, .pickle, .mincemeat].contains(self) }

    /// The preserves `line` names ("apricot jam or marmalade"); empty when any word of it isn't known to leave it a shop's jar.
    static func named(in line: String) -> Set<JarredPreserve> {
        let parts = segments(of: line)
        guard let food = parts.first, madeWords.isDisjoint(with: food.use), parts.dropFirst().allSatisfy({ part in
            madeWords.isDisjoint(with: part.use) && part.words.allSatisfy { noteWords.contains($0) || $0.first?.isNumber == true }
        }) else { return [] }
        return preserves(inFood: food.text)
    }

    /// "Homemade Mango Chutney" for "mango chutney (see recipe)", whose `plainName` is the shop's jar; nil for any other food,
    /// or when a bought one will do. Stock wished homemade is its `plainName`.
    static func madeName(of ingredient: Ingredient, plainName: String) -> String? {
        // Pasta sauce that says "homemade" already has said so.
        let isShopSauce = namesPastaSauce(IngredientWordMatcher.words(in: plainName)) && !isMadeSauce(plainName)
        let isShopStock = LiquidStock.isAny(in: plainName) && !isMadeSauce(plainName)
        guard isShopSauce || isShopStock || DryStock.isNamed(in: plainName) || !named(in: plainName).isEmpty else { return nil }
        let written = isShopStock ? LiquidStock.withoutWish(ingredient.name) : ingredient.name
        // In a use, only what ends it is about the jam: "if homemade", not "for homemade scones". "See recipe notes for how to make it" is.
        let said = segments(of: written).enumerated().reduce(into: Set<String>()) { said, part in
            said.formUnion(madeWords(in: part.element.words + part.element.use.filter { $0 == "how" } + part.element.use.suffix(1), isNote: part.offset > 0, ofSauce: namesSauce(plainName)))
        }
        if isShopStock, LiquidStock.isCooksOwn(saidBy: ingredient.name) { return "Homemade " + plainName }
        // "Cooked prawns in tomato sauce" is about the prawns.
        let isBesideFood = isShopSauce && !["and", "in", "with"].filter(IngredientWordMatcher.words(in: plainName).contains).isEmpty
        guard !(isBesideFood ? said.subtracting(foodStateWords) : said).isEmpty else { return written == ingredient.name ? nil : plainName }
        return (freshWords.union(chilledWords).isSuperset(of: said) ? "Fresh " : "Homemade ") + plainName
    }

    /// Named for a flavour that says nothing of how long they keep, unlike a jam's fruit.
    static let sauces: Set<JarredPreserve> = [.pesto, .passata, .puree, .salsa, .pickle]

    /// Whether `name` is one of the `sauces`, pasta sauce, stock or stock cubes that's fresh or the cook's: with no fruit in its name to say days, the shop's jar would answer.
    static func isMadeSauce(_ name: String) -> Bool {
        let words = IngredientWordMatcher.words(in: withoutShopNames(name))
        // "Homemade or shop-bought pasta sauce" may be the shop's.
        if namesPastaSauce(words), name.range(of: #"\bhome-?made or (?:shop|store)[\s-]bought\b"#, options: [.regularExpression, .caseInsensitive]) != nil { return false }
        if LiquidStock.isReserved(name) { return true }
        if LiquidStock.isAny(in: name), case let withoutWish = LiquidStock.withoutWish(name), withoutWish != name { return isMadeSauce(withoutWish) }
        // "Raw cashews and pesto" is about the cashews.
        return namesSauce(name) && !madeWords.union(chilledWords).subtracting(foodStateWords).isDisjoint(with: words)
    }

    private static func namesSauce(_ name: String) -> Bool {
        let words = IngredientWordMatcher.words(in: name)
        return namesPastaSauce(words) || DryStock.isMentioned(in: words) || LiquidStock.isAny(in: name) || words.compactMap { kinds[$0] }.contains { kind in
            // Salsa and pickles in no jar have a fresh date of their own, and a purée may be of any food.
            sauces.contains(kind) && (!kind.needsItsJar || !jarWords.isDisjoint(with: words)) && (kind != .puree || words.contains("tomato"))
        }
    }

    /// Pasta sauce is the shop's jar until a word says otherwise. It's no preserve of its own, because it files with the sauces either way.
    private static func namesPastaSauce(_ words: [String]) -> Bool {
        zip(words, words.dropFirst()).contains { pastaSauceFlavours.contains($0) && ["sauce", "sauces"].contains($1) }
    }

    /// Whether `note` says the cook makes the preserve `food` names, so an import keeps it: "200g lemon curd", "(see recipe)".
    static func isMade(_ food: String, saidBy note: String) -> Bool {
        let isStock = LiquidStock.isAny(in: food)
        if isStock, LiquidStock.isCooksOwn(saidBy: note) { return true }
        let note = isStock ? LiquidStock.withoutWish(note) : note
        let words = IngredientWordMatcher.words(in: food)
        let namesOne = namesPastaSauce(words) || DryStock.isNamed(in: food) || isStock || words.contains { word in
            switch kinds[word] {
            case .jam, .chutney, .pesto, .passata: true
            case .salsa, .pickle, .mincemeat: !jarWords.isDisjoint(with: words)
            case .puree: words.contains("tomato")
            case .jelly: !jellyFlavours.isDisjoint(with: words)
            case .curd: !curdFruit.isDisjoint(with: words)
            case .butter: !butterFruit.isDisjoint(with: words)
            case nil: false
            }
        }
        return namesOne && !madeWords(in: IngredientWordMatcher.words(in: withoutShopNames(note)), isNote: true, ofSauce: namesSauce(food)).isEmpty
    }

    /// The words of `words` that say the cook makes it, or for a sauce that it's sold chilled; none when a bought one will do.
    private static func madeWords(in words: [String], isNote: Bool, ofSauce isSauce: Bool) -> Set<String> {
        let made = isSauce ? madeWords.union(chilledWords) : madeWords
        var words = words
        if let not = words.firstIndex(of: "not") {
            // "Not homemade" is the shop's; "homemade, not shop-bought" isn't.
            guard made.isDisjoint(with: words[not...].dropFirst().prefix(1)) else { return [] }
            words = words[..<not] + words[not...].filter { !boughtWords.contains($0) }
        }
        if zip(words, words.dropFirst()).contains(where: { $0 == ("hand", "made") }) { words.append("handmade") }
        guard boughtWords.isDisjoint(with: words) else { return [] }
        // "Fresh basil pesto or red pesto" is fresh, but a note's "or" offers something else, unless it's "fresh or homemade".
        if isNote, let or = words.firstIndex(of: "or"), made.isDisjoint(with: words[..<or]) || made.isDisjoint(with: words[or...]) { return [] }
        var said = made.intersection(words)
        // What goes with it is another food: "plus homemade meatballs", "plus extra for the fridge".
        guard isNote, words.first != "plus" else { return isNote ? [] : said }
        // "Cooked until thick" and "see notes" are about the recipe.
        if words.contains("until") { said.subtract(["cook", "cooked"]) }
        if !Set(["note", "notes", "tip", "tips"]).isDisjoint(with: words), !words.contains("make"), !words.contains("making") {
            said.remove("see")
            if !words.contains("how"), zip(words, words.dropFirst()).contains(where: { $0 == "recipe" && $1.hasPrefix("note") }) { said.remove("recipe") }
        }
        // "Used in step 2", but not "made in step 1, used here".
        if words.contains("used"), Set(["from", "made"]).isDisjoint(with: words) { said.remove("step") }
        // "Dissolved in freshly boiled water", or stock "freshly made with a stock cube".
        if !Set(["water", "boiled", "cube", "cubes"]).isDisjoint(with: words) { said.subtract(freshWords) }
        // "Cooked chicken" goes with a sauce, but "cooked tomatoes" are how it's made.
        if isSauce, let cooked = words.lastIndex(of: "cooked"), cooked + 1 < words.count, ["Meat", "Poultry", "Seafood", "Grains & Pasta"].contains(CategoryClassifier.categorize(words[cooked + 1])) { said.remove("cooked") }
        // "Fresh strawberries" is about those. Any word that names no food leaves it fresh: "freshly prepared".
        if said.isSubset(of: freshWords), let fresh = words.lastIndex(where: freshWords.contains), !words.contains("made"),
           fresh + 1 < words.count, CategoryClassifier.categorize(words[fresh + 1]) != "Other" { return [] }
        return said
    }

    /// "Own-brand pesto" is the shop's own, not the cook's, and "Rao's Homemade" is a brand.
    private static func withoutShopNames(_ line: String) -> String {
        line.replacingOccurrences(of: shopNames, with: " ", options: [.regularExpression, .caseInsensitive])
    }

    // MARK: - Reading

    /// The line's parts between commas and brackets, each with the words of its use ("for the filling") apart.
    private static func segments(of line: String) -> [(text: String, words: [String], use: [String])] {
        withoutShopNames(line).lowercased().split { ",()".contains($0) }.map { part in
            let use = part.range(of: #"\b(?:for|if)\b"#, options: .regularExpression)
            let text = String(use.map { part[..<$0.lowerBound] } ?? part)
            return (text, IngredientWordMatcher.words(in: text), use.map { IngredientWordMatcher.words(in: String(part[$0.lowerBound...])) } ?? [])
        }
    }

    /// Read backwards: a part with no preserve of its own flavours the one after it ("lemon and lime curd").
    private static func preserves(inFood text: String) -> Set<JarredPreserve> {
        // Any sign may join two foods ("strawberries - raspberry jam"), and splitting into words would drop it.
        let parts = text.trimmingCharacters(in: .whitespaces.union(.punctuationCharacters))
            .replacingOccurrences(of: flavouredWith, with: "$1", options: .regularExpression)
            .replacingOccurrences(of: #"[^\p{L}\p{N}\s'’-]|\s-+\s|\b(?:and|or)\b"#, with: "\n", options: .regularExpression)
            .components(separatedBy: "\n").map { IngredientWordMatcher.words(in: $0) }
        var found: Set<JarredPreserve> = []
        var kind: JarredPreserve?
        var flavours: Set<String> = []
        for part in parts.reversed() {
            let own = part.last.flatMap { kinds[$0] }
            let named = Self.flavours(in: own == nil ? part : part.dropLast())
            if let own {
                if let kind, !kind.isFlavoured(by: flavours) { return [] }
                kind = own
                flavours = []
                found.insert(own)
            } else if part.isEmpty || flavours.isEmpty || !flavours.isDisjoint(with: named) || named.contains("basil")
                        || (!flavours.isDisjoint(with: colours) && named.isDisjoint(with: colours)) {
                // "Lemon and marmalade", "mango or mango chutney", "basil and tomato passata" and "tomato and red pesto" are two foods.
                return []
            }
            // A plural is the fruit itself: "strawberries and raspberry jam".
            guard let kind, named.allSatisfy(kind.allows) else { return [] }
            if kind.needsItsJar, parts.first.map(jarWords.isDisjoint) != false { return [] }
            // "Tomato + basil pesto" is two foods too.
            if sauces.contains(kind), text.contains(where: { "+/;|".contains($0) }) { return [] }
            flavours.formUnion(named)
        }
        return kind?.isFlavoured(by: flavours) == true ? found : []
    }

    /// The words of `words` that aren't only describing, a kind like "red onion" as one.
    private static func flavours(in words: [String]) -> Set<String> {
        var flavours: Set<String> = []
        var rest = words[...]
        while let word = rest.popFirst() {
            if let next = rest.first, twoWordFlavours.contains("\(word) \(next)") {
                flavours.insert("\(word) \(next)")
                rest.removeFirst()
            } else if !describingWords.contains(word) {
                flavours.insert(word)
            }
        }
        return flavours
    }

    private func allows(_ flavour: String) -> Bool {
        switch self {
        case .jam, .chutney: Self.fruit.contains(flavour) || Self.vegetables.contains(flavour) || Self.twoWordFlavours.contains(flavour)
        case .curd: Self.curdFruit.contains(flavour)
        case .butter: Self.butterFruit.contains(flavour)
        case .pesto: Self.pestoFlavours.contains(flavour)
        case .passata: Self.passataFlavours.contains(flavour)
        case .puree: flavour == "tomato"
        case .jelly: Self.jellyFlavours.contains(flavour)
        case .salsa: Self.salsaFlavours.contains(flavour)
        case .pickle: Self.pickleFlavours.contains(flavour)
        case .mincemeat: Self.fruit.contains(flavour)
        }
    }

    /// Plain jam is bought as it is, but "curd" and "butter" are dairy until a fruit is named, and a chutney of tomato, onion
    /// or herbs may be the fresh one made for a dosa.
    private func isFlavoured(by flavours: Set<String>) -> Bool {
        switch self {
        case .jam, .pesto, .passata, .salsa, .pickle, .mincemeat: true
        case .chutney:
            flavours.isDisjoint(with: Self.vegetables)
                ? !flavours.isEmpty : !flavours.isDisjoint(with: Self.fruit.subtracting(Self.souringFruit))
        case .curd, .butter, .jelly, .puree: !flavours.isEmpty
        }
    }

    // MARK: - Words

    private static let kinds: [String: JarredPreserve] = [
        "jam": .jam, "jams": .jam, "marmalade": .jam, "marmalades": .jam, "conserve": .jam, "conserves": .jam,
        "preserve": .jam, "preserves": .jam, "chutney": .chutney, "chutneys": .chutney, "curd": .curd, "butter": .butter,
        "pesto": .pesto, "pestos": .pesto, "passata": .passata, "puree": .puree, "purée": .puree,
        "jelly": .jelly, "salsa": .salsa, "salsas": .salsa, "pickle": .pickle, "pickles": .pickle, "mincemeat": .mincemeat,
    ]

    /// Not coconut, avocado or cucumber, whose chutney is made fresh.
    private static let fruit: Set<String> = [
        "apple", "apricot", "berry", "blackberry", "blackcurrant", "blueberry", "cherry", "clementine", "cranberry", "damson",
        "date", "elderberry", "fig", "fruit", "gooseberry", "grape", "grapefruit", "greengage", "lemon", "lime", "loganberry",
        "mandarin", "mango", "orange", "passion", "passionfruit", "peach", "pear", "pineapple", "plum", "quince", "raspberry",
        "redcurrant", "rhubarb", "strawberry", "tamarind", "tangerine",
    ]
    private static let vegetables: Set<String> = [
        "beetroot", "carrot", "chili", "chilli", "garlic", "ginger", "marrow", "onion", "pepper", "pumpkin", "shallot", "squash", "tomato",
    ]
    /// These only sour a fresh chutney of onion or tomato.
    private static let souringFruit: Set<String> = ["lemon", "lime", "tamarind"]
    /// Vegetables whose chutney is the shop's jar.
    private static let jarredVegetables: Set<String> = ["caramelised onion", "caramelized onion", "green tomato", "red onion"]
    /// Colours count only here: "green mango chutney" is raw mango, and "green chutney" herbs.
    private static let twoWordFlavours = jarredVegetables.union(["black cherry", "blood orange", "crab apple", "red chili", "red chilli", "red currant", "red pepper", "sun dried"])
    /// Not mango or banana: beside those, Indian recipes mean curd, the yoghurt.
    private static let curdFruit: Set<String> = [
        "blackcurrant", "blood orange", "citrus", "clementine", "fruit", "gooseberry", "grapefruit", "lemon", "lime", "orange",
        "passion", "passionfruit", "raspberry", "rhubarb",
    ]
    /// Not lemon or lime: that butter is dairy.
    private static let butterFruit: Set<String> = ["apple", "apricot", "peach", "pear", "plum", "pumpkin", "quince"]

    /// Not coriander, kale or wild garlic: that pesto is mostly the cook's own.
    private static let pestoFlavours: Set<String> = [
        "basil", "chili", "chilli", "genovese", "green", "red", "red pepper", "sun dried", "sundried", "tomato",
    ]
    /// Not strawberry or orange: that jelly is as likely the pudding.
    private static let jellyFlavours: Set<String> = ["cranberry", "crab apple", "crabapple", "mint", "quince", "red currant", "redcurrant"]
    /// Not mango or pineapple, whose salsa is mostly the cook's own.
    private static let salsaFlavours: Set<String> = ["chili", "chilli", "garlic", "green", "onion", "pepper", "red", "red onion", "red pepper", "tomato"]
    private static let pickleFlavours: Set<String> = [
        "beetroot", "branston", "chili", "chilli", "cucumber", "dill", "garlic", "gherkin", "kosher", "lemon", "lime", "mango", "onion", "red onion",
    ]
    private static let jarWords: Set<String> = ["jar", "jars"]
    /// Said just before "sauce". Not soy, brown or hot, which the cook seldom makes.
    private static let pastaSauceFlavours: Set<String> = ["alfredo", "arrabbiata", "arrabiata", "basil", "bolognese", "carbonara", "marinara", "pasta", "pizza", "ragu", "spaghetti", "tomato"]
    /// Which pesto it is, so what's joined to one is another food.
    private static let colours: Set<String> = ["green", "red"]
    private static let passataFlavours: Set<String> = ["basil", "tomato"]
    /// What the jar's own label adds: "passata with basil". "With fresh basil" or "with basil leaves" is the herb too.
    private static let flavouredWith = #"\b(pesto|passata)\s+with\s+(?:basil|garlic|herbs)(?:\s+(?:and|&)\s+(?:basil|garlic|herbs))?$"#

    /// Words that leave it a jar from the shop.
    private static let describingWords: Set<String> = [
        "a", "of", "jar", "jars", "small", "medium", "large", "good", "best", "quality", "luxury", "organic", "smooth", "chunky", "seedless", "thick", "thin", "fine",
        "coarse", "cut", "shredded", "sweet", "mild", "hot", "spicy", "spiced", "sticky", "dark", "bitter", "seville", "morello",
        "wild", "sour", "double", "concentrated", "mixed", "caramelised", "caramelized", "shop", "store", "bought",
    ]
    /// What a note may say of a shop's jar: how much, how it's warmed or thinned, that any will do.
    private static let noteWords = describingWords.union([
        "about", "approx", "approximately", "around", "heaped", "level", "g", "kg", "oz", "lb", "ml", "l", "tbsp", "tablespoon",
        "tablespoons", "tsp", "teaspoon", "teaspoons", "cup", "cups", "plus", "extra", "more", "to", "serve", "serving",
        "taste", "optional", "divided", "warm", "warmed", "heated", "melted", "sieved", "strained", "softened", "loosened",
        "stirred", "beaten", "whisked", "runny", "chopped", "finely", "roughly", "until", "with", "the", "little", "water",
        "at", "room", "temperature", "any", "your", "favourite", "favorite", "flavour", "flavor", "choice", "and",
    ])

    private static let freshWords: Set<String> = ["fresh", "freshly", "raw"]
    /// How fresh pesto and passata are sold or kept; jam may be chilled by the cook.
    private static let chilledWords: Set<String> = ["chilled", "chiller", "defrosted", "deli", "fridge", "refrigerated", "thawed"]
    /// Beside another food, these are about that food.
    private static let foodStateWords: Set<String> = ["cook", "cooked", "raw", "uncooked"]
    private static let shopNames = #"\b(?:own[\s-]?(?:brand|label)|home[\s-]?style|newman['’]?s own|rao['’]?s homemade|(?:aldi|asda|lidl|morrisons|ocado|sainsbury['’]?s|tesco|waitrose)(?:['’]s)? own)\b"#
    private static let boughtWords: Set<String> = ["bought", "jarred"]
    /// The cook makes it, so it keeps for days.
    private static let madeWords = freshWords.union([
        "cook", "cooked", "earlier", "handmade", "home", "homemade", "leftover", "leftovers", "own", "recipe", "scratch", "see", "step", "today", "uncooked", "yesterday", "yourself",
    ])
}
