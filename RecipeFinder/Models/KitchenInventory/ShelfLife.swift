import Foundation

private let logger = AppLogger.logger(category: "ShelfLife")

/// How many days a food usually keeps once it's home — the one home for that guess. The table is USDA FSIS FoodKeeper
/// (CC0), trimmed with UK changes by `tools/shelf-life.py` into `shelf-life.json`: each entry already carries the
/// cautious end of its range for where it's kept. Matching a free-text name: exact name, a name that contains it, a
/// keyword, then the most shared words; with no match, a typical figure for the item's category; else no date.
struct ShelfLife: Sendable {
    struct Entry: Decodable, Sendable, Equatable {
        let name: String
        let subtitle: String?
        let keywords: [String]
        /// FoodKeeper's group ("Shelf Stable Foods", "Poultry / Fresh").
        let group: String?
        /// Cautious days at home.
        let days: Int

        init(name: String, subtitle: String? = nil, keywords: [String] = [], group: String? = nil, days: Int) {
            self.name = name
            self.subtitle = subtitle
            self.keywords = keywords
            self.group = group
            self.days = days
        }
    }

    struct Table: Decodable, Sendable {
        /// App category (`CategoryClassifier`) → typical days, for a food no entry matches.
        let categoryFallback: [String: Int]
        let entries: [Entry]
    }

    /// One entry with its words worked out once.
    private struct Indexed: Sendable {
        let days: Int
        let name: String
        let nameWords: Set<String>
        let keywords: Set<String>
        let words: Set<String>
        /// Processing words in its name ("canned", "smoked"): it only matches a name that says all of them.
        let qualifiers: Set<String>
        /// A cupboard group (shelf-stable, sauces): never the answer for a fresh food that doesn't say "canned".
        let isShelfStable: Bool
    }

    static let shared = ShelfLife(table: loadBundledTable())

    private let fallback: [String: Int]
    private let entries: [Indexed]
    private let cache = MemoCache<String, Int?>(maxSize: 1_000)

    init(table: Table) {
        fallback = table.categoryFallback
        entries = table.entries.map { entry in
            let nameWords = Self.words(entry.name)
            // A subtitle's "such as …" list names examples, not what the entry is ("canned goods (such as juices …)").
            let subtitle = (entry.subtitle ?? "").components(separatedBy: "(")[0].components(separatedBy: "such as")[0]
            let ownWords = IngredientWordMatcher.words(in: entry.name + " " + subtitle)
            let keywords = entry.keywords.map { Self.words($0).joined(separator: " ") }
            return Indexed(
                days: entry.days,
                name: nameWords.joined(separator: " "),
                nameWords: Set(nameWords),
                keywords: Set(keywords),
                words: Set(nameWords + Self.words(entry.subtitle ?? "") + keywords.flatMap { $0.split(separator: " ").map(String.init) }),
                qualifiers: Set(ownWords.compactMap { Self.qualifiers[$0] }),
                isShelfStable: Self.shelfStableGroups.contains { entry.group?.hasPrefix($0) == true }
            )
        }
    }

    /// Cautious days `name` keeps at home; nil when nothing matches and its category has no typical figure, or it's
    /// frozen — by name or aisle (no use-by guess for the freezer).
    func days(name: String, category: String) -> Int? {
        cache.value(for: name.nameKey + "|" + category) { _ in
            let food = AnimalNamedFood.withoutAnimal(CategoryClassifier.namingBeanCurdTofu(IngredientNameFormatter.withoutPercentage(name)))
            let days = compute(name: food, category: category)
            guard !Self.isFrozen(name, category: category), let atMost = NoLongerDry.daysAtMost(name: name, category: category) else { return days }
            return min(atMost, days ?? atMost)
        }
    }

    private func compute(name: String, category: String) -> Int? {
        if Self.isFrozen(name, category: category) { return nil }
        // Its size would hide the food in "thumb of ginger", and a chocolate chip muffin would answer for "chocolate chips".
        if let food = PlainFoodAisle.shelfLifeName(of: name) { return bestMatch(food, category: category) }
        // Its meat would answer for it, or the diced "beef cubes".
        if DryStock.isNamed(in: name) { return bestMatch(DryStock.shelfLifeName, category: "Sauces & Condiments") }
        // Its meat would answer for it too, or nothing would and "bone broth" get the sauces' year. A tin of it keeps the tins' date.
        if category != "Canned & Jarred", LiquidStock.isNamed(in: name) {
            return [bestMatch(LiquidStock.shelfLifeName, category: "Sauces & Condiments"), JarredPreserve.isMadeSauce(name) ? fallback["Produce"] : nil].compactMap { $0 }.min()
        }
        // "Honey glazed ham" was filed with the honey before, and would keep its year.
        if category == "Sweeteners", let aisle = CategoryClassifier.sweetenedFoodAisle(name) {
            return compute(name: name, category: aisle)
        }
        // "Apple and cinnamon yogurt" was filed with the cinnamon before, and would keep its year.
        if CategoryClassifier.isFlavouredDairy(name, filedByItsFlavourIn: category), category != "Dairy & Eggs" { return compute(name: name, category: "Dairy & Eggs") }
        // Its fruit would answer for it: "strawberry jam" isn't the punnet's three days.
        let preserves = Self.preserveCategories.contains(category) ? JarredPreserve.named(in: name) : []
        let mayBeHomemade = !preserves.isDisjoint(with: JarredPreserve.sauces) && !Self.sauceCategories.contains(category)
        if !preserves.isEmpty, !mayBeHomemade { return preserves.compactMap { bestMatch($0.shelfLifeName, category: "Sauces & Condiments") }.min() }
        // "Peppers, stuffed with beef mince" keep as long as the mince, not a joint of beef.
        let mayBeStuffed = CategoryClassifier.freshMeatAndFishAisles.union(["Produce", "Vegetables"]).contains(category)
        let stuffing = mayBeStuffed ? CategoryClassifier.meatsStuffed(in: name.nameKey) : []
        // Nor does "carrots with olive oil and chicken" keep a year where it was put away with the oils. A tin does.
        let beside = category == "Canned & Jarred" ? [] : CategoryClassifier.meatsBesideFlavour(in: CategoryClassifier.foldingSpellings(name.nameKey))
        let days = ([unfrozenDays(name: name, category: category), JarredPreserve.isMadeSauce(name) ? fallback["Produce"] : nil]
            + (stuffing + beside).map { unfrozenDays(name: $0.food, category: $0.aisle) }).compactMap { $0 }.min()
        // FoodKeeper lists plain "Tofu", so "firm tofu" would get the dried pulses' months and "sesame tofu" the seeds'.
        guard let days, isTofu(name, category: category),
              let others = CategoryClassifier.foodsBesideChilledTofu(name.nameKey) else { return days }
        let besides = others.map { estimate($0, category: CategoryClassifier.categorize($0)) }
        return ([days, estimate("tofu", category: category)] + besides).compactMap { $0 }.min()
    }

    private static func isFrozen(_ name: String, category: String) -> Bool {
        category == "Frozen" || IngredientWordMatcher.words(in: name.nameKey).contains("frozen")
    }

    private func isTofu(_ name: String, category: String) -> Bool {
        guard category != "Legumes & Pulses" else { return true }
        // Filed with the tins though its name doesn't say so, it was bought by the can.
        return CategoryClassifier.namesTofu(name.nameKey) && (category != "Canned & Jarred" || CategoryClassifier.categorize(name) == category)
    }

    private func unfrozenDays(name: String, category: String) -> Int? {
        // The words after "in" are its packing: "tuna in olive oil" would borrow marinated vegetables' three days. The aisle
        // has to agree, so fish the cook keeps with the seafood stays short.
        if category == "Canned & Jarred", CategoryClassifier.isTinnedFish(name.nameKey) { return fallback[category] }
        // The oil would answer for "carrots with olive oil", and for "tomatoes with olive oil, organic", whose note is no flavour.
        let line = CategoryClassifier.foldingSpellings(name.nameKey)
        if ["Produce", "Vegetables"].contains(category), let produce = CategoryClassifier.produceFlavoured(in: line) ?? CategoryClassifier.produceFlavoured(in: CategoryClassifier.foodClause(of: line)) {
            let alone = produce.foods.compactMap { estimate($0, category: category) }.min()
            // Dressed or roasted, it's cut: not the potato's month. Raisins and dates keep for months whatever is on them.
            let cut = produce.isPepper || (alone ?? 0) >= 180 ? nil : fallback["Produce"]
            return [alone, estimate(name.nameKey, category: category), cut].compactMap { $0 }.min()
        }
        guard CategoryClassifier.freshFoodInPackingAisles.contains(category),
              let fresh = CategoryClassifier.freshFoodInPacking(name.nameKey) else {
            let days = estimate(name.nameKey, category: category)
            guard category != "Sweeteners", let food = CategoryClassifier.withoutSweetenerParts(name.nameKey) else { return days }
            // The sugar would answer for "yogurt with brown sugar" and keep it ten years, or date "pancakes with maple syrup", which has no date alone.
            return estimate(food, category: category).map { min($0, days ?? $0) }
        }
        // Its sauce would answer for the food: "chicken in black bean sauce" shares two words with a jar that keeps 540 days.
        let alone = estimate(fresh.food.joined(separator: " "), category: category)
        // What it's joined to may be food too, and keep less long: "ham and pineapple pizza" isn't a week's ham.
        return fresh.isJoined ? [alone, estimate(name.nameKey, category: category)].compactMap { $0 }.min() : alone
    }

    private func estimate(_ named: String, category: String) -> Int? {
        let dried = Self.driedFoods(in: named)
        guard dried.isEmpty else { return dried.compactMap { bestMatch($0, category: category) }.min() }
        let days = ([bestMatch(named, category: category)] + Self.fridgeSpreads(in: named, category: category).map { bestMatch($0, category: category) })
            .compactMap { $0 }.min()
        guard let undried = Self.undried(named), Self.freshCategories.contains(category) else { return days }
        return [days, bestMatch(undried, category: category)].compactMap { $0 }.min()
    }

    private func bestMatch(_ named: String, category: String) -> Int? {
        let raw = Self.aliased(IngredientWordMatcher.words(in: Self.phraseAliased(named)))
        let asked = Set(raw.compactMap { Self.qualifiers[$0] })
        let query = raw.filter { !Self.stopWords.contains($0) && Self.qualifiers[$0] == nil }.map(EnglishPlural.singular)
        guard let head = query.last else { return fallback[category] }
        let phrase = query.joined(separator: " ")
        // A canned or smoked entry answers only a name that says so, and a name that says so only such an entry; a
        // fresh aisle's food never borrows a shelf-stable figure (fresh "Tuna" isn't the 18-month packet).
        let isFresh = Self.freshCategories.contains(category)
        let candidates = entries.filter {
            guard asked.isEmpty else { return !$0.qualifiers.isEmpty && $0.qualifiers.isSubset(of: asked) }
            return $0.qualifiers.isEmpty && !(isFresh && $0.isShelfStable)
        }

        // The whole name first, stop words and all: "Fresh pasta" is its own entry, not dry pasta without "fresh".
        let whole = raw.filter { Self.qualifiers[$0] == nil }.map(EnglishPlural.singular).joined(separator: " ")
        let wholeMatches = whole == phrase ? [] : candidates.filter { $0.name == whole || $0.keywords.contains(whole) }
        if let cautious = wholeMatches.map(\.days).min() { return cautious }

        let tiers: [(Indexed) -> Bool] = [
            { $0.name == phrase },
            { (" " + $0.name + " ").contains(" " + phrase + " ") && $0.nameWords.contains(head) },
            { $0.keywords.contains(phrase) },
        ]
        for tier in tiers {
            let matched = candidates.filter(tier)
            if let cautious = matched.map(\.days).min() { return cautious }
        }

        // Most shared words, which must include the last (the food itself); a single shared word only counts when it is
        // the whole name, so "kidney beans" falls back rather than borrow green beans' three days.
        let wanted = Set(query)
        var best = 0
        var cautious: Int?
        for entry in candidates {
            let shared = wanted.intersection(entry.words).count
            guard shared > 0, shared >= 2 || shared == wanted.count, entry.words.contains(head) else { continue }
            if shared > best {
                best = shared
                cautious = entry.days
            } else if shared == best {
                cautious = min(cautious ?? entry.days, entry.days)
            }
        }
        return cautious ?? fallback[category]
    }

    // MARK: - Words

    private static func words(_ text: String) -> [String] {
        IngredientWordMatcher.words(in: text).map(EnglishPlural.singular)
    }

    /// Words that don't change how long a food keeps.
    private static let stopWords: Set<String> = [
        "fresh", "large", "small", "medium", "organic", "free", "range", "british", "pack", "of", "and", "a", "bunch",
        "raw", "x", "loose", "ripe", "whole", "semi", "skimmed", "greek", "natural", "plain", "basmati", "jasmine",
        "boneless", "skinless", "unsalted", "salted", "extra", "virgin", "baby", "red", "yellow", "bell",
        // Forms of the food, not the food: "garlic cloves", "coriander leaves", "salmon fillet", "lasagne sheets".
        "clove", "cloves", "leaf", "leaves", "fillet", "fillets", "sheet", "sheets",
    ]

    /// Aisles of fresh food (`CategoryClassifier`).
    private static let freshCategories: Set<String> = [
        "Meat", "Poultry", "Seafood", "Dairy & Eggs", "Produce", "Vegetables", "Fruits", "Herbs & Fresh Spices",
    ]

    /// Where a bought jam may be filed, by its name now or with its fruit in rows from before. Not the dairy, where a cook who
    /// makes lemon curd may keep it.
    private static let preserveCategories: Set<String> = [
        "Sauces & Condiments", "Canned & Jarred", "Produce", "Fruits", "Vegetables", "Other",
    ]

    /// Where bought pesto, passata, tomato purée, salsa and pickles are filed: with the herbs or vegetables, or nowhere, they were put away before their name said "homemade".
    private static let sauceCategories: Set<String> = ["Sauces & Condiments", "Canned & Jarred"]

    private static let shelfStableGroups = ["Shelf Stable Foods", "Condiments, Sauces & Canned Goods"]

    /// Processing words (either number) → the one qualifier they stand for.
    private static let qualifiers: [String: String] = {
        var map: [String: String] = [:]
        let groups: [String: [String]] = [
            "canned": ["canned", "can", "cans", "tinned", "tin", "tins", "packet", "pouch", "retort"],
            "dried": ["dried"], "smoked": ["smoked"], "cured": ["cured", "uncured"], "cooked": ["cooked", "boiled"],
            "powder": ["powder", "powdered"], "instant": ["instant"], "evaporated": ["evaporated", "condensed"],
            "jar": ["jar", "jars", "jarred"], "mix": ["mix", "mixes"], "pickled": ["pickled"],
            "concentrate": ["concentrate"], "ground": ["ground"], "spring": ["spring"], "vegan": ["vegan"],
            "extract": ["extract"], "roll": ["roll", "rolls"], "fat": ["fat"], "frozen": ["frozen"],
            "part": ["whites", "yolks"], "juice": ["juice", "juices"], "sauce": ["sauce", "sauces"], "paste": ["paste"],
        ]
        for (qualifier, spellings) in groups { for spelling in spellings { map[spelling] = qualifier } }
        return map
    }()

    /// UK names → FoodKeeper's (US) names, before splitting into words.
    private static let phraseAliases: [(String, String)] = [
        ("double cream", "heavy cream"), ("single cream", "light cream"), ("creme fraiche", "sour cream"),
        ("crème fraîche", "sour cream"), ("bread flour", "flour"), ("strong flour", "flour"),
        // Fat content doesn't change how long milk or yoghurt keeps.
        ("full fat", ""), ("low fat", ""), ("reduced fat", ""), ("half fat", ""), ("fat free", ""),
    ]

    /// FoodKeeper's own words for UK names; one-word UK names the catalogue already folds (`FoodsList.synonyms`:
    /// aubergine, courgette, rocket, beetroot, swede…) come from there. Sweetcorn stays out: a plain "Sweetcorn" is
    /// often the tin, and "corn" is corn on the cob's single day. Mince stays FoodKeeper's "ground", any animal.
    private static let wordAliases: [String: String] = {
        var map = ownWordAliases
        for (uk, food) in FoodsList.synonyms where !uk.contains(" ") && uk != "sweetcorn" && map[uk] == nil {
            map[uk] = food.lowercased()
        }
        return map
    }()

    private static let ownWordAliases: [String: String] = [
        "prawn": "shrimp", "prawns": "shrimp", "mince": "ground", "minced": "ground",
        "yoghurt": "yogurt", "yoghurts": "yogurt", "chilli": "hot pepper",
        "chillies": "hot pepper", "chili": "hot pepper", "chilies": "hot pepper",
        "spaghetti": "pasta", "penne": "pasta", "fusilli": "pasta", "linguine": "pasta", "tagliatelle": "pasta",
        "macaroni": "pasta", "rigatoni": "pasta", "fettuccine": "pasta", "farfalle": "pasta", "lasagne": "pasta",
    ]

    /// Spice words: "ground coriander" and "coriander seeds" are the spice, not the leaf.
    private static let spiceWords: Set<String> = ["ground", "seed", "seeds", "dried", "powder"]

    private static func phraseAliased(_ text: String) -> String {
        phraseAliases.reduce(text) { $0.replacingOccurrences(of: $1.0, with: $1.1) }
    }

    private static func aliased(_ words: [String]) -> [String] {
        let isSpice = words.contains(where: spiceWords.contains)
        return words.flatMap { word -> [String] in
            if word == "coriander" { return isSpice ? [word] : ["cilantro"] }
            guard let alias = wordAliases[word] ?? wordAliases[EnglishPlural.singular(word)] else { return [word] }
            return alias.split(separator: " ").map(String.init)
        }
    }

    // MARK: - Butter and margarine

    /// Words before "butter" that make it a food from the cupboard: "cocoa butter", "sunflower seed butter". Singular alone:
    /// "cashews, butter" are two foods.
    private static let notDairyBefore: Set<String> = [
        "almond", "apple", "biscoff", "cacao", "cashew", "clarified", "cocoa", "coconut", "cookie", "dehydrated", "dried", "hazelnut", "macadamia", "nut", "peanut",
        "pecan", "pistachio", "powdered", "pumpkin", "seed", "sesame", "shea", "soy", "soya", "soynut", "sunflower", "walnut",
    ]
    /// Words after it that do: "butter flavour cooking spray", "butter powder".
    private static let notDairyAfter: Set<String> = [
        "clarified", "essence", "extract", "flavor", "flavored", "flavoring", "flavour", "flavoured", "flavouring", "granules", "powder", "spray",
    ]
    /// Words that come between: "clarified unsalted butter", "butter cooking spray".
    private static let butterFillers: Set<String> = ["cooking", "melted", "organic", "salted", "unsalted"]

    /// The butter and margarine `name` says among the fats. Most words beside them hide them from the table, and "soft unsalted butter"
    /// or "250g butter" would get the oils' year.
    private static func fridgeSpreads(in name: String, category: String) -> Set<String> {
        guard category == "Oils & Fats" else { return [] }
        let words = IngredientWordMatcher.words(in: name).filter { !butterFillers.contains($0) }
        return Set(words.indices.compactMap { index in
            let word = EnglishPlural.singular(words[index])
            guard word == "butter" else { return word == "margarine" ? word : nil }
            let before = index > 0 ? words[index - 1] : "", after = index + 1 < words.count ? words[index + 1] : ""
            return notDairyBefore.contains(before) || notDairyAfter.contains(after) ? nil : word
        })
    }

    // MARK: - Dried fruit and mushrooms

    /// Singular. Wider than what the grocery list names as dried (`SoldDried`): a cook may type any of these.
    private static let fruitSoldDried = SoldDried.fruit.union(["berry", "coconut", "currant", "date", "papaya", "plum"])
    private static let mushroomsSoldDried = SoldDried.mushrooms.union(["cep", "chanterelle", "morel"])
    /// Dried by name, with no word that says so.
    private static let alwaysDried: Set<String> = ["prune", "raisin", "sultana"]
    /// Words beside a dried food that name no other food.
    private static let driedFoodWords = IngredientDescriptors.cuts.union(SoldDried.pieces).union([
        "bag", "chips", "extra", "g", "golden", "jumbo", "kg", "large", "medium", "mixed", "natural", "organic", "pack", "pitted",
        "plain", "red", "seedless", "small", "soft", "sour", "stoned", "sweetened", "unsweetened", "whole", "wild",
        // What it's sweetened with: "honey dried mango", "dried cranberries with sugar".
        "honey", "sugar",
    ])
    private static let driedFoodNames = fruitSoldDried.union(alwaysDried).union(mushroomsSoldDried)

    /// The table's general names for the dried fruit and mushrooms `name` says: it has no dried apples or porcini, which would
    /// keep as long as the fresh aisle's food. Empty when any part may be fresh or another food: "dried cranberries and
    /// strawberries", "apples and dried pears", "blueberries, washed and dried".
    private static func driedFoods(in written: String) -> Set<String> {
        // Which mushrooms they are doesn't change how long they keep: "Dried Mushrooms Such As Porcini".
        let name = SoldDried.withoutKind(written)
        func parts(_ text: String, splitBy joins: String) -> [String] {
            text.replacingOccurrences(of: joins, with: "\n", options: [.regularExpression, .caseInsensitive])
                .components(separatedBy: "\n").filter { !IngredientWordMatcher.words(in: $0).isEmpty }
        }
        // "Apples, dried" or "apples dried", but not "mushrooms, sliced, dried" or "sliced and dried": those may be fresh ones
        // after a wash.
        let noted = parts(name, splitBy: #"[,()]|\s+(?=dried$)"#)
        let isDriedByNote = noted.count == 2 && noted[1].trimmingCharacters(in: .whitespaces).lowercased() == "dried"
            && IngredientWordMatcher.words(in: noted[0]).allSatisfy { !IngredientDescriptors.cuts.contains($0) && $0 != "and" }
            && !noted[0].hasSuffix("&")
        var foods: Set<String> = []
        for part in parts(isDriedByNote ? "dried " + noted[0] : name, splitBy: #"[,;/&+()]|\b(?:and|or|with(?=\s+(?:honey|sugar)$))\b"#) {
            let named = IngredientWordMatcher.words(in: part)
                .filter { !driedFoodWords.contains($0) && $0.first?.isNumber != true }.map(EnglishPlural.singular)
            // A cut or an amount on its own: "dried apricots, chopped".
            if named.isEmpty { continue }
            let partFoods = Set(named).subtracting(["dried"])
            guard !partFoods.isEmpty, partFoods.isSubset(of: driedFoodNames),
                  named.first == "dried" || partFoods.isSubset(of: alwaysDried) else { return [] }
            foods.formUnion(partFoods)
        }
        return Set(foods.map { mushroomsSoldDried.contains($0) ? "dried mushrooms" : "dried fruit" })
    }

    /// `name` without its "dried" when it names fruit or mushrooms that may be fresh, so "fresh apricots and dried cranberries"
    /// doesn't keep as long as the dried ones; nil when nothing in it does, or another word says how it's kept ("mango powder").
    private static func undried(_ name: String) -> String? {
        let words = IngredientWordMatcher.words(in: name)
        guard Set(words.compactMap { qualifiers[$0] }) == ["dried"],
              words.contains(where: { driedFoodNames.contains(EnglishPlural.singular($0)) }) else { return nil }
        return words.filter { $0 != "dried" }.joined(separator: " ")
    }

    // MARK: - Bundle

    private static func loadBundledTable(bundle: Bundle = .main) -> Table {
        guard let url = bundle.url(forResource: "shelf-life", withExtension: "json") else {
            logger.error("❌ shelf-life.json not found in bundle")
            return Table(categoryFallback: [:], entries: [])
        }
        do {
            return try JSONDecoder().decode(Table.self, from: Data(contentsOf: url))
        } catch {
            logger.error("❌ Failed to decode shelf-life.json: \(error.localizedDescription)")
            return Table(categoryFallback: [:], entries: [])
        }
    }
}
