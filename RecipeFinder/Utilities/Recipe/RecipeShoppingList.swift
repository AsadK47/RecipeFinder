import Foundation

/// Maps a recipe `Ingredient` onto a shopping-list line, so the "add to groceries" paths carry the
/// quantity and unit instead of dropping them to a bare "flour 1". Pure + static so it's unit-testable.
enum RecipeShoppingList {
    /// Cupboard measures: you buy a jar or bottle, not "⅛ tsp". Grocery quantities are whole numbers, so these
    /// used to round up to "1 tsp" and then sum across recipes into nonsense like "Salt 2 tsp".
    /// Canonical tokens (`UnitConversion.canonicalUnit`), so "Tbs", "cucharadita" and "大さじ" count too.
    static let cupboardUnits: Set<String> = [
        "tsp", "tbsp", "pinch", "dash", "splash", "drizzle", "sprinkle", "to taste",
    ]

    /// Bulk units whose fractional amounts are better expressed as a whole smaller unit (0.5 kg → 500 g).
    /// Keyed by canonical token: "kilo", "litros" and "pounds" step down like "kg", "l" and "lbs".
    private static let smallerUnit: [String: (unit: String, factor: Int)] = [
        "kg": ("g", 1000), "l": ("ml", 1000), "lbs": ("oz", 16),
    ]

    /// What one line can add up: 2 kg as 2000 g, each kilo `factor` grams. Any other unit comes back as written, factor 1.
    static func inSmallerUnit(_ quantity: Int, unit: String) -> (quantity: Int, unit: String, factor: Int) {
        guard let smaller = smallerUnit[canonicalUnitKey(unit)] else { return (quantity, unit, 1) }
        return (quantity * smaller.factor, smaller.unit, smaller.factor)
    }

    /// `UnitConversion.canonicalUnit`, retried without a trailing full stop ("tbsp." → "tbsp") when the unit as
    /// written isn't a known spelling — a dot inside one ("c. à s.") is part of the spelling.
    static func canonicalUnitKey(_ unit: String) -> String {
        let canonical = UnitConversion.canonicalUnit(unit)
        if UnitConversion.unitSynonyms[canonical] != nil { return canonical }
        return UnitConversion.canonicalUnit(unit.trimmingCharacters(in: .whitespaces.union(.init(charactersIn: "."))))
    }

    /// `isCupboardMeasure`: a spoonful, a pinch or no amount at all, so one is enough however many recipes need it.
    typealias Line = WeekShoppingSummary.Item
    typealias Amount = (quantity: Int, unit: String, isCupboardMeasure: Bool)

    /// The grocery lines for `written`: one of each when it names salt and pepper together, whatever its amount; each of the
    /// seasonings `SeasoningLine` finds, the amount going to the first and any number beside another to that one; none when it has no usable name.
    static func items(from written: Ingredient, scaleFactor: Double = 1) -> [Line] {
        linesApart(from: written, scaleFactor: scaleFactor) ?? [written].compactMap { item(from: $0, scaleFactor: scaleFactor) }
    }

    /// The lines of an ingredient that names several things to buy, or the fruit a juice comes from; nil when it's one to list as written.
    static func linesApart(from saved: Ingredient, scaleFactor: Double = 1) -> [Line]? {
        let written = readingAsBought(saved)
        let unheaped = IngredientLineParser.withoutHeapWords(written.name)
        if let pair = SaltAndPepper.names(in: unheaped) {
            return pair.compactMap { item(from: Ingredient(baseQuantity: 0, unit: "", name: $0)) }
        }
        // "2 pepper, salt and paprika": a pepper by count, size or weight is the vegetable unless it says black.
        let isCounted = written.baseQuantity > 0 && !cupboardUnits.contains(canonicalUnitKey(written.unit))
        let name = PieceSize.isRootGinger(written, savedAs: saved) ? "fresh \(written.name)" : written.name
        func seasonings(splittingMeasured: Bool) -> [SeasoningLine.Food]? {
            let foods = SeasoningLine.seasonings(in: name, hasAmount: written.baseQuantity > 0, splittingMeasured: splittingMeasured)
            return isCounted && foods?.first?.name == "Black Pepper" && !written.name.localizedCaseInsensitiveContains("black") ? nil : foods
        }
        let certain = seasonings(splittingMeasured: false)
        if certain == nil, let foods = SoldDried.foodsApart(in: written.renamed(unheaped)) {
            return foods.compactMap { item(from: $0, scaleFactor: scaleFactor) }
        }
        if let foods = certain ?? seasonings(splittingMeasured: true) {
            return foods.enumerated().compactMap { index, food in
                let amount = index == 0 ? firstAmount(of: food, in: written) : (food.count ?? 0, food.unit)
                return item(from: Ingredient(baseQuantity: amount.0, unit: amount.1, name: food.name), scaleFactor: scaleFactor)
            }
        }
        // After them: the seasonings read "ground coriander and 1 tsp ginger" better, passing "ground" on.
        if let foods = SoldDried.foodsApart(in: written.renamed(unheaped), withPlainNamed: true) {
            return SoldDried.namedApart(foods.compactMap { food in item(from: food, scaleFactor: scaleFactor).map { (food, $0) } })
        }
        return FoodsBesideGarlic.foodsApart(in: written.renamed(unheaped))?.flatMap { items(from: $0, scaleFactor: scaleFactor) }
    }

    /// `saved` read as something to buy: without the "about" of its amount, a heaped spoon or the size of a piece, "canned" or "tinned" for the
    /// tin its name opens with, and counted in the pack it opens with.
    static func readingAsBought(_ saved: Ingredient) -> Ingredient {
        SoldInPacks.counted(SoldInTins.readingTin(PieceSize.removed(from: IngredientLineParser.readingHeaped(readingAbout(saved)))))
    }

    /// `saved` as the import reads its line now, when an older one left the "about" of its amount in the name: "about 2 onions" with no
    /// amount is 2 onions, 200 g of "about flour" is flour.
    static func readingAbout(_ saved: Ingredient) -> Ingredient {
        if saved.baseQuantity > 0 {
            return saved.renamed(IngredientLineParser.withoutAbout(saved.writtenName))
        }
        return saved.withAmountAfterAbout ?? saved
    }

    /// The line's own amount, unless the food's words say how much: "60 ml juice of 2 lemons" is 2 lemons, "2 200g onions" 400 g. A weight after the food is what they come to: "2 onions (1 pound)" is 2 onions.
    private static func firstAmount(of food: SeasoningLine.Food, in written: Ingredient) -> (Double, String) {
        guard let count = food.count else { return (written.baseQuantity, written.unit) }
        if written.baseQuantity == 0 || SeasoningLine.opensWithJuice(written.name) { return (count, food.unit) }
        return written.unit.isEmpty && !food.unit.isEmpty && food.leads ? (written.baseQuantity * count, food.unit) : (written.baseQuantity, written.unit)
    }

    /// One food's grocery line: normalized buy-name, whole-number quantity (1 to the most a line holds) and unit, for the recipe scaled by
    /// `scaleFactor` (current servings ÷ base). Returns nil when the ingredient has no usable name.
    static func item(from written: Ingredient, scaleFactor: Double = 1) -> Line? {
        let ingredient = GarlicSwap.removed(from: readingAsBought(written))
        let plainName = SoldPickled.name(of: ingredient) ?? SoldDried.nameKeepingKind(of: ingredient) ?? FreshHerb.name(of: ingredient) ?? SoldInTins.name(of: ingredient)
            ?? SoldInTins.packedFishName(of: ingredient) ?? GarlicClove.name(of: ingredient)
            ?? SoldMinced.name(of: ingredient) ?? IngredientNormalizer.normalize(ingredient.mainIngredientName)
        let buyName = SoldFrozen.name(of: ingredient, plainName: plainName) ?? JarredPreserve.madeName(of: ingredient, plainName: plainName)
            ?? NoLongerDry.freshPastaName(of: ingredient, plainName: plainName) ?? plainName
        // Descriptors alone ("Frozen") leave no food; listing the words as written beats dropping the line unseen.
        let named = buyName.isEmpty ? ingredient.name.trimmed : buyName
        guard !named.isEmpty else { return nil }
        let name = AnimalNamedFood.meatWithSeasoning(buyName: named, written: ingredient.name, quantity: ingredient.baseQuantity,
                                                     unitKey: canonicalUnitKey(ingredient.unit)) ?? named

        let amount = Self.amount(of: ingredient, scaleFactor: scaleFactor)
        return Line(name: IngredientNormalizer.withoutSize(name, count: ingredient.baseQuantity), quantity: amount.quantity, unit: amount.unit, isCupboardMeasure: amount.isCupboardMeasure,
                    namesItsKind: SpoonfulCover.namesItsKind(ingredient.name, unit: ingredient.unit, listedAs: name))
    }

    /// The amount to buy: a cupboard measure as one, part of a bulk unit in its smaller unit, handfuls of a fresh herb in
    /// bunches, weighed bell peppers and cups of onion or carrot as whole ones, garlic by weight, length or
    /// the clove in cloves and bulbs in heads, the rest to the nearest whole.
    static func amount(of ingredient: Ingredient, scaleFactor: Double = 1) -> Amount {
        let unitKey = canonicalUnitKey(ingredient.unit)
        // No amount and no unit is "salt, to taste" or a garnish: as with a spoonful, one is enough.
        let hasNoAmount = ingredient.baseQuantity == 0 && ingredient.unit.trimmed.isEmpty
        if hasNoAmount || cupboardUnits.contains(unitKey) {
            return (quantity: 1, unit: "", isCupboardMeasure: true)
        }

        let amount = max(0, ingredient.baseQuantity * scaleFactor)
        if let peppers = BellPepper.count(weighing: amount, unitKey: unitKey, of: ingredient.name) {
            return (quantity: peppers, unit: "", isCupboardMeasure: false)
        }
        if let vegetables = CutVegetable.count(filling: amount, unitKey: unitKey, of: ingredient.name) {
            return (quantity: vegetables, unit: "", isCupboardMeasure: false)
        }
        if let garlic = GarlicClove.count(in: amount, unitKey: unitKey, of: ingredient) {
            return (quantity: garlic.quantity, unit: garlic.unit, isCupboardMeasure: false)
        }
        if amount != amount.rounded(), let smaller = smallerUnit[unitKey] {
            return (quantity: ShoppingListModel.wholeQuantity(amount * Double(smaller.factor), unit: smaller.unit), unit: smaller.unit,
                    isCupboardMeasure: false)
        }
        if unitKey == FreshHerb.handful, FreshHerb.isFresh(ingredient) {
            return (quantity: FreshHerb.bunches(handfuls: amount),
                    unit: FreshHerb.bunch, isCupboardMeasure: false)
        }
        // Round anything else to the nearest whole (1.5 cups → 2), never below 1.
        return (quantity: ShoppingListModel.wholeQuantity(amount, unit: ingredient.unit), unit: ingredient.unit,
                isCupboardMeasure: false)
    }

    /// How many of a recipe's ingredients changed Groceries, how many were cupboard measures of a food already to buy, and how
    /// many met a line already holding the most it can.
    struct AddResult: Equatable {
        var added = 0
        var alreadyListed = 0
        var atLimit = 0

        /// Adds `line` to Groceries and counts what happened to it; `covering` are the `SpoonfulCover` foods to buy.
        @MainActor
        fileprivate mutating func add(_ line: Line, covering: Set<String>, to shopping: any ShoppingListManaging) {
            if line.isSpoonful(ofAny: covering)
                || (line.isCupboardMeasure && ShoppingListModel.isToBuy(name: line.name, unit: line.unit, in: shopping.items)) {
                alreadyListed += 1
            } else if shopping.addItem(name: line.name, quantity: line.quantity, unit: line.unit, category: nil) {
                added += 1
            } else {
                atLimit += 1
            }
        }
    }

    /// Adds `ingredients` to Groceries, scaled as in `items(from:scaleFactor:)`; ones with no usable name are skipped.
    @MainActor
    static func add(
        _ ingredients: [Ingredient], scaleFactor: Double, to shopping: any ShoppingListManaging
    ) -> AddResult {
        add([ingredients.flatMap { items(from: $0, scaleFactor: scaleFactor) }], to: shopping).first ?? AddResult()
    }

    /// Adds each recipe's `lines` to Groceries; one result per recipe, in order. A spoonful is skipped when any of the
    /// recipes, or Groceries, has an amount of that food to buy (`SpoonfulCover`), whichever comes first.
    @MainActor
    static func add(_ lines: [[Line]], to shopping: any ShoppingListManaging) -> [AddResult] {
        let covering = SpoonfulCover.foods(in: lines.flatMap { $0 })
            .union(SpoonfulCover.foods(in: shopping.items.filter { !$0.isChecked }))
        return lines.map { recipe in
            var result = AddResult()
            for line in recipe { result.add(line, covering: covering, to: shopping) }
            return result
        }
    }
}

/// The soft herbs shops sell by the bunch. A bunch or handful of one is always the fresh leaf; a spoonful may be the dried
/// herb or the ground seed, so only the recipe's own words tell.
enum FreshHerb {
    static let bunch = "bunch"
    static let handful = "handful"
    /// 30 g and 15 g of coriander, parsley and basil in `NutritionDatabase`; the other herbs are taken to be alike.
    private static let handfulsInABunch = 2.0

    private static let names: Set<String> = ["coriander", "cilantro", "parsley", "mint", "basil", "dill", "chives"]
    /// Words that only the leaf goes with: nobody chops or garnishes with the ground seed.
    private static let leafWords: Set<String> = [
        "fresh", "leaf", "leaves", "stem", "stems", "stalk", "stalks", "chopped", "torn", "garnish", "garnishing", "serve", "serving",
    ]
    /// What else a recipe may say of a fresh bunch: how much of it, how it's prepared. Not "whole": that may be the seed.
    private static let otherWords = Set([
        "large", "medium", "small", "picked", "removed", "included", "washed", "trimmed", "and",
        "sliced", "snipped", "minced", "divided", "optional", "tender",
    ]).union(IngredientDescriptors.packing).union(IngredientDescriptors.degrees)
    /// How a recipe names the leaves and stems a bunch comes with.
    private static let partWords: Set<String> = ["leaf", "leaves", "stem", "stems", "stalk", "stalks", "tender", "and"]
    /// What joins a use to the herb ("to serve", "for the garnish").
    private static let useOpeners: Set<String> = ["to", "for", "the"]

    static func isHerb(_ name: String) -> Bool { names.contains(IngredientNormalizer.strictFoodKey(name)) }

    /// Whole bunches that hold `handfuls`: buying short is worse than a few leaves over. The hair off keeps a scaled
    /// 2.0000001 at one bunch.
    static func bunches(handfuls: Double) -> Int {
        ShoppingListModel.wholeQuantity((handfuls / handfulsInABunch - 0.001).rounded(.up), unit: bunch)
    }

    /// Whether a handful of `ingredient` is one of these herbs and nothing says dried, frozen or seed.
    static func isFresh(_ ingredient: Ingredient) -> Bool {
        let herb = withoutParts(ingredient.mainIngredientName)
        return isHerb(herb) && saysNoOtherKind(ingredient.name, than: herb)
    }

    /// "Coriander" for a handful or bunch of "coriander leaves and stems"; nil for anything else. A spoonful or a cup
    /// keeps its "leaves": plain coriander by the spoon may be the seed.
    static func name(of ingredient: Ingredient) -> String? {
        guard isBunchOrHandful(ingredient.unit), isFresh(ingredient) else { return nil }
        return withoutParts(ingredient.mainIngredientName).capitalized
    }

    static func isBunchOrHandful(_ unit: String) -> Bool {
        [bunch, handful].contains(RecipeShoppingList.canonicalUnitKey(unit))
    }

    /// "coriander" for "coriander leaves and tender stems".
    private static func withoutParts(_ name: String) -> String {
        IngredientWordMatcher.words(in: name)
            .filter { !partWords.contains($0) }
            .joined(separator: " ")
    }

    /// Whether `written` means the leaf a bunch holds, for a line with no bunch or handful to say so. Its use is read too:
    /// "crushed, to serve" may be the seed, and "for the chopped salad" chops the salad.
    static func saysLeaf(_ written: String, of herb: String) -> Bool {
        let words = IngredientWordMatcher.words(in: written)
        return !leafWords.isDisjoint(with: words)
            && words.allSatisfy { useOpeners.contains($0) || goesWithABunch($0, of: herb) }
    }

    /// Whether every word of `written` but `herb` and its use is one a fresh bunch goes with ("small (36g)"). Another
    /// herb isn't: "mint, basil" is more than mint.
    static func saysNoOtherKind(_ written: String, than herb: String) -> Bool {
        IngredientWordMatcher.words(in: IngredientNameFormatter.withoutUseNotes(written))
            .allSatisfy { goesWithABunch($0, of: herb) }
    }

    private static func goesWithABunch(_ word: String, of herb: String) -> Bool {
        word == herb.nameKey || leafWords.contains(word) || otherWords.contains(word) || word.first?.isNumber == true
    }
}

/// A pack says how many to buy, not which food: the import leaves "bag of frozen peas" as the name of "1 bag of frozen peas".
/// Tins aren't here (`SoldInTins`). A jar, pouch or carton counts only a food that's the same without it (`isTheSameWithout`).
enum SoldInPacks {
    /// Each spelling with the one it's counted in, so "bag" and "bags" add up.
    private static let packs = Dictionary(uniqueKeysWithValues: [
        "bag", "bottle", "box", "carton", "jar", "pack", "packet", "pot", "pouch", "punnet", "sachet", "tub",
    ].flatMap { pack in [(pack, pack), (UnitConversion.countUnitPlurals[pack] ?? pack + "s", pack)] })
    /// Foods and tools whose name opens with a pack word. "Pot of noodles" is a pot of them, so an "of" says otherwise.
    private static let foodNames = #"packs?\s+cho[iy]|bottle\s+(?:gourds?|openers?|masala|brush(?:es)?)|box\s+(?:graters?|cutters?)|tub\s+gurnards?|pots?\s+(?:still|barley|noodles?|roasts?|stickers?|pies?|cheese|liquor|holders?|au)"#
    /// Without its pack, the food is the fresh one: tuna at home would cover a packet of it, and the packet would get a day's use-by.
    private static let freshWithoutPack = #"(?:packs?|packets?)\s[^,(]*\btuna\b|\w+\s[^,(]*\bolives\b"#
    /// Packs that may say how the food is kept: fresh olives at home would cover a jar of them, and the jar would get their use-by.
    private static let keepingPacks: Set<String> = ["carton", "jar", "pouch"]
    /// Where the food is sold to keep, with or without its jar.
    private static let cupboardAisles: Set<String> = ["Canned & Jarred", "Oils & Fats", "Sauces & Condiments", "Sweeteners"]
    /// Last words of foods sold to keep that may file by what they're made of ("cashew butter" with the nuts), or nowhere.
    private static let preserves: Set<String> = ["butter", "chutney", "curd", "gherkin", "jam", "marmalade", "tahini"]
    /// Last words of foods that file with those but are fresh, or keep for days, when nothing says how they're sold.
    private static let shortLived: Set<String> = ["bean", "cheese", "cube", "green", "houmous", "hummus", "kalamata", "mayo", "mayonnaise", "white", "yolk"]
    /// Whole names with a date of days, though "double cream" and "chicken stock" have a carton's own.
    private static let shortLivedNames: Set<[String]> = [["broth"], ["butter"], ["cream"], ["curd"], ["duck", "fat"], ["stock"]]
    /// Curd that is tofu or cheese, not the preserve.
    private static let freshCurds: Set<String> = ["bean", "soybean", "soy", "soya", "tofu", "cheese", "goat", "sheep", "milk", "paneer", "yogurt", "yoghurt"]
    /// What's made from olives and sold to keep; any other name with an olive in it may be the fresh ones ("black olive slices").
    private static let madeFromOlives: Set<String> = ["oil", "paste", "tapenade"]
    /// Signs that join foods, as `otherFoodOpeners` do; splitting into words would drop them.
    private static let joiningSigns = CharacterSet(charactersIn: "&/+")
    /// Last words of foods whose plain name has an opened carton's date: days, where a jar or pouch of them may be sold to keep.
    private static let onlyInCartons: Set<String> = ["bouillon", "broth", "milk", "stock"]
    /// Words that lead to another food, or to what the food is packed in, whose aisle would answer for it ("artichokes in oil").
    private static let otherFoodOpeners: Set<String> = ["and", "or", "in", "with", "plus"]

    /// What may follow a pack and not be its food: "bag or 200g spinach", "pack each of".
    private static let notFoods = "or|and|each|per|plus|to|for|in|with|from|size|about|approx|approximately|x|containing|weighing|full of|two|three|four|five|six|seven|eight|nine|ten|twelve"
    /// Nobody measures a pack by the spoon or cup: "2 tbsp bottle masala" is a spice mix.
    private static let packSizeUnits: Set<String> = ["g", "kg", "oz", "lbs", "ml", "cl", "dl", "l"]

    /// Buns and eggs come in a "4 pack" or more; "2 pack bacon" is two packs.
    private static let fewestInAPack = 4.0

    private static let opening: NSRegularExpression? = {
        let words = packs.keys.sorted().joined(separator: "|")
        // A bracket with a number is the pack's size; "(frozen)" says which food, so it's kept.
        // "++" and "?+" never give back what they read, or the "of" would be taken for the food.
        return try? NSRegularExpression(pattern: #"^\s*(?:(?:small|medium|large|big)\s+)?(?!(?:"# + foodNames + #")\b|"# + freshWithoutPack + #")("# + words
            + #")\s++(?:of\s++)?+(?:\([^)\d]*\d[^)]*\)\s*+|\(([^)\d]+)\)\s*+)?+(?!(?:"# + notFoods + #")\b)(?=\p{L})"#, options: .caseInsensitive)
    }()

    /// Whether `food` alone is what's in the `pack`, and keeps as long: pasta sauce for a jar of it, not peppers for a jar of those.
    private static func isTheSameWithout(_ pack: String, _ food: String) -> Bool {
        let written = IngredientNameFormatter.extractMainName(food)
        let name = IngredientNormalizer.normalize(written)
        // Its "and" or "with" names a flavour: "tomato and basil passata".
        if !JarredPreserve.named(in: name).isEmpty { return true }
        let words = IngredientWordMatcher.words(in: name).map(EnglishPlural.singular)
        // The main name drops "dried", so milk at home would cover a carton of dried milk.
        guard !IngredientWordMatcher.words(in: String(food.prefix { !",(".contains($0) })).contains("dried"), written.rangeOfCharacter(from: joiningSigns) == nil, let last = words.last, otherFoodOpeners.isDisjoint(with: words), !shortLived.contains(last), !shortLivedNames.contains(words),
              last != "curd" || freshCurds.isDisjoint(with: words), !words.contains("olive") || madeFromOlives.contains(last),
              pack == "carton" || !onlyInCartons.contains(last) else { return false }
        let aisle = CategoryClassifier.categorize(name)
        // Salted or not, it keeps for weeks outside its pack, where peanut butter keeps for months.
        if last == "butter" && aisle == "Oils & Fats" { return false }
        return preserves.contains(last) || cupboardAisles.contains(aisle) || (pack == "carton" && aisle == "Dairy & Eggs")
    }

    /// 2 bags of "frozen peas" for 2 of "bags of frozen peas", and 500 g of them for 500 g of "bag frozen peas"; "8 pack
    /// burger buns" are 8 buns. Any other line as it is.
    static func counted(_ ingredient: Ingredient) -> Ingredient {
        let name = ingredient.writtenName
        let hasNoUnit = ingredient.unit.trimmed.isEmpty
        guard hasNoUnit || packSizeUnits.contains(RecipeShoppingList.canonicalUnitKey(ingredient.unit)),
              let match = opening?.firstMatch(in: name, range: NSRange(name.startIndex..., in: name)),
              let whole = Range(match.range, in: name), let word = Range(match.range(at: 1), in: name),
              let pack = packs[name[word].lowercased()] else { return ingredient }
        let kind = Range(match.range(at: 2), in: name).map { name[$0] + " " } ?? ""
        let foodName = kind + name[whole.upperBound...]
        guard !keepingPacks.contains(pack) || isTheSameWithout(pack, foodName) else { return ingredient }
        let food = ingredient.renamed(foodName)
        let isPackOfMany = ingredient.baseQuantity >= fewestInAPack && name[word].lowercased() == "pack"
        return hasNoUnit && ingredient.baseQuantity > 0 && !isPackOfMany ? food.withAmount(ingredient.baseQuantity, unit: pack) : food
    }
}

/// Frozen food is a bag in the freezer aisle, another thing to buy than the fresh: it keeps the "frozen" that a buy name
/// drops, as the catalogue's "Frozen Peas" does.
enum SoldFrozen {
    private static let frozen = "frozen"
    /// Said beside "frozen", another kind will do, or it isn't frozen at all.
    private static let otherKinds: Set<String> = ["or", "not"]
    /// What a note may add and still say how it's bought ("peas, frozen and thawed"). "Partially frozen", "frozen for 30
    /// minutes" and "peeled and frozen" are the cook's work.
    private static let noteWords: Set<String> = [frozen, "and", "or", "thawed", "defrosted", "drained", "rinsed"]
    /// Butter is frozen by the cook, to grate into pastry.
    private static let neverSoldFrozen: Set<String> = ["Oils & Fats"]

    /// "Frozen Spinach" for "chopped frozen spinach", whose `plainName` is "Spinach"; nil when it isn't bought frozen, or
    /// already says so.
    static func name(of ingredient: Ingredient, plainName: String) -> String? {
        let parts = ingredient.name.split { ",()".contains($0) }.map { IngredientWordMatcher.words(in: String($0)) }
        // Wherever it stands, "fresh" says that will do: "frozen peas (or fresh)".
        guard !plainName.isEmpty, let written = parts.first, !parts.joined().contains("fresh"), otherKinds.isDisjoint(with: written) else { return nil }
        let note = parts.dropFirst().first ?? []
        guard written.contains(frozen) || (note.first == frozen && noteWords.isSuperset(of: note)),
              !IngredientWordMatcher.words(in: plainName).contains(frozen),
              !neverSoldFrozen.contains(CategoryClassifier.categorize(plainName)) else { return nil }
        return "Frozen \(plainName)"
    }
}

/// Herbs, chillies, ginger, fruit and mushrooms sold fresh and dried, on two shelves: the dried one keeps the "dried" that a buy name
/// drops. Closed on purpose, with no oregano or Kashmiri chilli: recipes write the plain name for the dried one, so naming it
/// would list it twice, unless the fresh one is on the same line (`namedApart`). A plain "thyme" may be either, so it stays apart from the dried.
enum SoldDried {
    private static let herbs: Set<String> = ["basil", "dill", "mint", "parsley", "rosemary", "sage", "tarragon", "thyme"]
    /// Words that say how a dried herb is cut, not which one: "dried parsley flakes" and "dried parsley" are the same jar.
    private static let cutWords: Set<String> = ["leaf", "leaves", "flakes", "weed", "crushed", "rubbed"]
    /// Said before the name, these are the cook's work, whichever jar it is: "finely chopped dried rosemary".
    private static let prepWords = IngredientDescriptors.packing.union(IngredientDescriptors.degrees).union(IngredientDescriptors.cuts)
    private static let chillies: Set<String> = ["chilli", "chillies", "chili", "chilies", "chile", "chiles"]
    private static let chilliColours: Set<String> = ["red", "green"]
    /// What a note after the name may say of a dried herb ("rosemary, dried and crushed").
    private static let noteWords: Set<String> = cutWords.union(["dried", "and"])

    /// Singular. Without dates, currants or goji berries: they're sold dried, so their plain name is the dried one.
    static let fruit: Set<String> = [
        "apple", "apricot", "banana", "blueberry", "cherry", "cranberry", "fig", "fruit", "mango", "peach", "pear", "pineapple",
        "raspberry", "strawberry",
    ]
    static let mushrooms: Set<String> = ["mushroom", "porcini", "shiitake"]
    private static let fruitAndMushrooms = fruit.union(mushrooms)
    static let pieces: Set<String> = ["rings", "slices", "pieces", "chunks", "halves"]

    /// "Dried Apricots" for "chopped dried apricots" and "apricots, dried"; nil for any other food, or when it may be fresh
    /// ("fresh or dried figs", "blueberries, washed and dried").
    private static func fruitOrMushroomName(_ parts: [[String]], of ingredient: Ingredient) -> String? {
        guard let written = parts.first, let last = written.last(where: { !pieces.contains($0) }), fruitAndMushrooms.contains(EnglishPlural.singular(last)),
              !parts.joined().contains("fresh"), !written.contains("or") else { return nil }
        // Alone: "mushrooms, dried and sliced" may be fresh ones after a wash.
        let isDriedByNote = parts.dropFirst().first == ["dried"]
        guard written.first(where: { !prepWords.contains($0) }) == "dried" || isDriedByNote else { return nil }
        let plain = IngredientNormalizer.normalize(ingredient.mainIngredientName)
        return plain.hasPrefix("Dried") ? plain : "Dried \(plain)"
    }

    static let ginger = "ginger"
    static let groundWords: Set<String> = ["ground", "powdered"]
    private static let dryWords: Set<String> = ["dried", "dry"]
    /// Each says it's the jar, not the root.
    static let gingerJarWords = groundWords.union(["dry", "powder"])
    private static let gingerWords = gingerJarWords.union(pieces).union(["dried", ginger, "root"])
    /// "500ml dry ginger", "1 can dry ginger" and, with no unit, "dry ginger, to top up" are the mixer.
    private static let pouredUnits: Set<String> = ["cup", "ml", "cl", "dl", "l", "fl oz", "pt", "qt", "gal", "can", "bottle"]
    /// What a note may say of dry ginger with no unit and leave it the spice.
    private static let dryGingerNotes = gingerJarWords.union(["dried", "and", "optional"]).union(pieces).union(IngredientDescriptors.cuts)

    /// Counted, the pieces are what's bought, and grinding them the cook's work: "6 slices dried ginger, ground".
    private static let pieceUnits: Set<String> = ["slice", "piece", "inch", "knob", "thumb"]

    /// What only the root is, said after its note.
    private static let rootWords: Set<String> = ["fresh", "inch", "paste", "peeled", "piece"]

    /// A bracket after ginger that says it's the jar: "(dried)", "(finely ground)", "(dried and ground)".
    static let jarAside = #"\s*\((?=[^)]*\b(?:dried|dry|ground|powder(?:ed)?)\b)(?:\s*\b(?:finely|and|dried|dry|ground|powder(?:ed)?)\b)+\s*\)"#

    /// "5g dried ginger" for "5g ginger (dried)", so a line of several foods can lose its brackets and still say which ginger to buy.
    /// A spoonful is ground, as `gingerName` reads it.
    static func sayingJarBeforeGinger(_ line: String) -> String {
        let options: String.CompareOptions = [.regularExpression, .caseInsensitive]
        guard line.range(of: #"\bginger"# + jarAside, options: options) != nil else { return line }
        let ginger = #"(?<!\b(?:fresh|peeled|grated|chopped|minced|sliced|crushed)\s)\bginger"#
        return line
            .replacingOccurrences(of: ginger + #"(?=\s*\([^)]*\b(?:ground|powder))"# + jarAside, with: "ground ginger", options: options)
            .replacingOccurrences(of: #"(\b(?:tsp|teaspoons?|tbsp|tablespoons?)\.?\s+(?:of\s+)?)ginger"# + jarAside, with: "$1ground ginger", options: options)
            .replacingOccurrences(of: ginger + jarAside, with: "dried ginger", options: options)
    }

    /// "Ginger (ground)" or "(ground) ginger", with no other bracket, which may be about another food: "cumin (ground), ginger".
    static func isGingerGroundByAside(_ line: String) -> Bool {
        line.filter { $0 == "(" }.count == 1
            && line.range(of: #"\bginger(?:\s+root)?\s*\(|\)\s*ginger\b"#, options: [.regularExpression, .caseInsensitive]) != nil
    }

    /// "Ground Ginger" for "ginger, ground" and a spoonful of "dried ginger", which is the same jar; "Ginger Powder" where the recipe
    /// says so; "Dried Ginger" for slices of it or a weight. nil for any other food, or when it may be fresh ("freshly ground ginger", "50 g ginger, ground" for a paste).
    private static func gingerName(_ parts: [[String]], of ingredient: Ingredient) -> String? {
        // Named twice it's either: "ginger/ground ginger".
        guard let first = parts.first, first.filter({ $0 == ginger }).count == 1, !first.contains("freshly") else { return nil }
        let written = first.filter { !prepWords.contains($0) }
        guard gingerWords.isSuperset(of: written) else { return nil }
        let unit = RecipeShoppingList.canonicalUnitKey(ingredient.unit)
        if written.contains("dry"), pouredUnits.contains(unit) || (unit.isEmpty && !dryGingerNotes.isSuperset(of: parts.dropFirst().joined())) { return nil }
        if written.contains("powder") { return "Ginger Powder" }
        let note = parts.dropFirst().first ?? []
        let isCupboardMeasure = RecipeShoppingList.amount(of: ingredient).isCupboardMeasure
        // A later note may still ask for the root: "ginger, ground, to a paste", "minced ginger, ground".
        // By weight, "ground" alone may be that paste.
        let isDriedByNote = (isCupboardMeasure || !dryWords.union(["powder", "powdered"]).isDisjoint(with: note))
            && gingerJarWords.union(["dried", "and"]).isSuperset(of: note)
            && Set(parts.dropFirst(2).joined()).isDisjoint(with: rootWords) && IngredientDescriptors.cuts.isDisjoint(with: first)
        // "50 g dried ginger, ground": dried already, so ground can't be a paste.
        let isGroundJar = !pieceUnits.contains(unit) && !dryWords.isDisjoint(with: written) && !note.isEmpty && gingerJarWords.union(["and"]).isSuperset(of: note)
        let kind = Set(written).union(isDriedByNote || isGroundJar ? note : [])
        if !groundWords.union(["powder"]).isDisjoint(with: kind) { return "Ground Ginger" }
        guard !dryWords.isDisjoint(with: kind) else { return nil }
        let isSpoonful = isCupboardMeasure && !ingredient.unit.trimmed.isEmpty
        let isCut = !pieces.union(IngredientDescriptors.cuts).isDisjoint(with: first + note)
        return isSpoonful && !isCut ? "Ground Ginger" : "Dried Ginger"
    }

    /// "Dried Basil" for "dried basil leaves, crushed"; nil for any other food, or when it may be fresh.
    static func name(of ingredient: Ingredient) -> String? {
        let parts = ingredient.name.split { ",()".contains($0) }.map { IngredientWordMatcher.words(in: String($0)) }
        guard let written = parts.first else { return nil }
        if let name = fruitOrMushroomName(parts, of: ingredient) ?? gingerName(parts, of: ingredient) { return name }
        let undried = written.filter { $0 != "dried" && !prepWords.contains($0) }
        let herb = undried.filter { !cutWords.contains($0) }
        let isHerb = herb.count == 1 && herbs.isSuperset(of: herb)
        // Read with its cut, so "dried chilli flakes" isn't one: flakes are another jar than whole ones.
        let isChilli = undried.last.map(chillies.contains) == true && chilliColours.isSuperset(of: undried.dropLast())
        guard isHerb || isChilli else { return nil }
        guard written.contains("dried") || isDriedByNote(parts, of: ingredient) else { return nil }
        return "Dried " + herb.joined(separator: " ").capitalized
    }

    /// A bunch "washed, dried" is fresh, so only a spoonful or no amount counts as dried by a note.
    private static func isDriedByNote(_ parts: [[String]], of ingredient: Ingredient) -> Bool {
        parts.count > 1 && parts[1].first == "dried" && noteWords.isSuperset(of: parts[1]) && RecipeShoppingList.amount(of: ingredient).isCupboardMeasure
    }

    /// Whether the food is called dried or dry, and not only patted dry in a later note.
    private static func saysDried(_ ingredient: Ingredient) -> Bool {
        let parts = clauses(of: ingredient.name).map { IngredientWordMatcher.words(in: $0) }
        return !dryWords.isDisjoint(with: parts.first ?? []) || isDriedByNote(parts, of: ingredient)
    }

    /// Dried or ground, these list by a plain name or one of their own, so `name(of:)` leaves them alone; a line still goes on from them to another food.
    /// Closed on purpose: bay, curry and lime leaves, chives and marjoram have no dried aisle yet.
    private static let plainNamed: Set<String> = ["coriander", "oregano", "turmeric"]
    /// Words of a chilli's name that say which one it is; "s" is what's left of "bird's".
    private static let chilliKinds: Set<String> = chilliColours.union([
        "ancho", "arbol", "árbol", "bird", "birds", "chipotle", "de", "eye", "guajillo", "habanero", "hot", "jalapeno", "jalapeño", "kashmiri", "long",
        "pasilla", "s", "serrano", "thai",
    ])

    /// Whether `ingredient` is a dried food another one can stand apart from: one `name(of:)` names, or one listed by its plain name.
    private static func isDried(_ ingredient: Ingredient, withPlainNamed: Bool) -> Bool {
        if name(of: ingredient) != nil { return true }
        guard withPlainNamed else { return false }
        let written = IngredientWordMatcher.words(in: clauses(of: ingredient.name).first ?? "")
        guard let last = written.last else { return false }
        let isDry = saysDried(ingredient)
        let food = written.filter { !dryWords.contains($0) && !prepWords.contains($0) }
        if chillies.contains(last) { return isDry && chilliKinds.isSuperset(of: food.dropLast()) }
        let plain = food.filter { !groundWords.contains($0) && !cutWords.contains($0) }
        return (isDry || !groundWords.isDisjoint(with: written)) && plain.count == 1 && plainNamed.isSuperset(of: plain)
    }

    /// The line of each food, "Dried" put before the dried one where its plain name is another's too: "Oregano" and "Dried Oregano".
    static func namedApart(_ foods: [(food: Ingredient, line: RecipeShoppingList.Line)]) -> [RecipeShoppingList.Line] {
        /// One key for "Small Thai Chillies" and "Thai Chilli", "Oregano Leaves" and "Dry Oregano".
        func plainKey(_ line: RecipeShoppingList.Line) -> [String] {
            IngredientWordMatcher.words(in: line.name)
                .filter { !dryWords.contains($0) && !cutWords.contains($0) && !["small", "medium", "large"].contains($0) }.map(EnglishPlural.singular)
        }
        let undried = foods.filter { !saysDried($0.food) }.map { plainKey($0.line) }
        return foods.map { dried, line in
            guard saysDried(dried), !line.name.hasPrefix("Dried "), undried.contains(plainKey(line)) else { return line }
            // Without "dry" and its cut, as `name(of:)` leaves them out: "Dried Oregano" for "dry oregano" and "dried rubbed oregano".
            let plainName = food(in: line.name, without: dryWords.union(cutWords)).joined(separator: " ").capitalized
            return RecipeShoppingList.Line(name: "Dried \(plainName)", quantity: line.quantity, unit: line.unit, isCupboardMeasure: line.isCupboardMeasure,
                                           namesItsKind: line.namesItsKind)
        }
    }

    /// `clause` without the words in `others`, as written: "bird's eye chillies" for "fresh bird's eye chillies".
    private static func food(in clause: String, without others: Set<String>) -> [String] {
        clause.lowercased().split(separator: " ").map(String.init).filter { !others.isSuperset(of: IngredientWordMatcher.words(in: $0)) }
    }

    /// What a note may say of any dried food and leave it the same thing to buy.
    private static let sameFoodWords = prepWords.union(pieces)
        .union(["and", "dried", "drained", "dry", "liquid", "optional", "reserved", "rinsed", "soaked", "soaking", "water"])
    /// "Or 1 tbsp fresh": the same food again, where "and 1 tbsp fresh" is one more to buy.
    private static let orFreshWords: Set<String> = [
        "dried", "fresh", "or", "tablespoon", "tablespoons", "tbsp", "teaspoon", "teaspoons", "tsp",
    ]
    /// Said of the food itself, these go on to its kind, or to a way it's sold that the dried name drops: "dried mushrooms such as porcini".
    private static let kindWords: Set<String> = ["for", "from", "frozen", "in", "like", "pickled", "such", "with"]

    /// `name(of:)`, or nil when that name would drop another food or a kind: "dried ginger, garlic powder", "dried chilli, crushed".
    static func nameOfOnlyFood(in ingredient: Ingredient) -> String? {
        guard let name = name(of: ingredient) else { return nil }
        let parts = IngredientNameFormatter.withoutUseNotes(ingredient.name).split { ",()".contains($0) }
            .map { IngredientWordMatcher.words(in: String($0)) }
        guard let written = parts.first, kindWords.isDisjoint(with: written) else { return nil }
        // Crushed or ground is the same jar only of a herb, or of ginger whose name says so.
        let isHerb = !herbs.isDisjoint(with: written)
        let isGroundGinger = name == "Ground Ginger" || name == "Ginger Powder"
        let known = sameFoodWords.union(isHerb ? cutWords : []).union(isGroundGinger ? gingerJarWords : [])
        let staysOneFood = parts.dropFirst().allSatisfy { note in
            known.isSuperset(of: note)
                || (note.first == "or" && note.allSatisfy { orFreshWords.contains($0) || $0.allSatisfy(\.isNumber) })
        }
        return staysOneFood ? name : nil
    }

    /// Dried food sold in another form than whole; of a herb or ginger, the name says so already.
    private static let otherFormWords: Set<String> = ["flakes", "powder", "powdered"]
    /// A form by the spoonful, and the cook's work on whole ones: "1 tsp dried chilli, crushed", "2 dried chillies, crushed".
    private static let spoonfulFormWords: Set<String> = ["crushed", "ground"]
    /// "Such as porcini" said of the food itself, up to the next clause. Not "if you like them", nor "soaked in liquid such as stock".
    private static let kindClause = #"^([^,;()]*(?:[,(]\s*+)?)\b(?:such as|(?<!\b(?:you|you['’]d|would) )like)\s+\p{L}[^,;()]*"#

    /// `name` without the kind it goes on to: "dried mushrooms" for "dried mushrooms such as porcini" and "dried mushrooms (porcini)".
    static func withoutKind(_ name: String) -> String {
        let bare = name.replacingOccurrences(of: kindClause, with: "$1", options: [.regularExpression, .caseInsensitive])
        guard let aside = bare.range(of: #"\([^()]*\)"#, options: .regularExpression) else { return bare }
        let words = IngredientWordMatcher.words(in: String(bare[aside])).map(EnglishPlural.singular)
        guard !words.isEmpty, words.allSatisfy({ fruitAndMushrooms.contains($0) || ["and", "or"].contains($0) }) else { return bare }
        return bare.replacingCharacters(in: aside, with: "")
    }

    /// `name(of:)`, or the line's words where that name would leave the kind or the form out: "dried mushrooms such as porcini",
    /// "1 tsp dried chilli, crushed". Unlike `nameOfOnlyFood`, a note it doesn't know is about how to prepare the food.
    static func nameKeepingKind(of ingredient: Ingredient) -> String? {
        let written = ingredient.writtenName
        let withoutKind = withoutKind(written)
        guard let name = name(of: ingredient.renamed(withoutKind)) else { return nil }
        let parts = withoutKind.split { ",()".contains($0) }.map { IngredientWordMatcher.words(in: String($0)) }
        let isHerbOrGinger = !herbs.union([ginger]).isDisjoint(with: parts.first ?? [])
        let isSpoonful = !ingredient.unit.trimmed.isEmpty && RecipeShoppingList.amount(of: ingredient).isCupboardMeasure
        let forms = isHerbOrGinger ? [] : otherFormWords.union(isSpoonful ? spoonfulFormWords : [])
        let namesKind = withoutKind != written || parts.dropFirst().contains { note in
            (!forms.isDisjoint(with: note) && forms.union(sameFoodWords).isSuperset(of: note)) || isKind(note, of: parts[0])
        }
        return namesKind ? IngredientNameFormatter.withoutUseNotes(written).capitalized : name
    }

    /// "Dried mushrooms, porcini" are one food, where "dried apricots, strawberries" are two.
    static func isKind(_ note: [String], of food: [String]) -> Bool {
        let kinds = food.last.map(EnglishPlural.singular) == "fruit" ? fruit.union(driedByName).union(["date"]) : food.contains { EnglishPlural.singular($0) == "mushroom" } ? mushrooms : []
        let named = note.filter { !["and", "or"].contains($0) }.map(EnglishPlural.singular)
        return !named.isEmpty && kinds.isSuperset(of: named)
    }

    /// Where a line goes on to another food with no comma: "dried mint plus 2 tbsp fresh". "And" only before an amount, as "dried fruit and
    /// nut mix" is one food; not at the start, where "plus 1 tsp dried mint" is the rest of the amount.
    private static let joinedFood =
        #"(?<=[\p{L})])\s*(?:;|\bplus\b|(?:\band\b|[&+])(?=\s*(?:\.?\d|[\#(NumberText.fractionGlyphString)]|(?:about|some|an?|one|two|three|four|five|six|half)\b)))\s*"#
    private static let joinMark: Character = "•"

    /// The dried food and each other food its line goes on to, every one with its own amount, so each has its own aisle: "dried mint" and "fresh
    /// mint" for "dried mint, and 2 tbsp fresh". nil when the line names one food, or, unless `withPlainNamed`, when the dried one lists by a plain name.
    static func foodsApart(in ingredient: Ingredient, withPlainNamed: Bool = false) -> [Ingredient]? {
        guard !dryWords.union(groundWords).union(["powder"]).isDisjoint(with: IngredientWordMatcher.words(in: ingredient.writtenName)) else { return nil }
        let written = clauses(of: ingredient.writtenName)
        let joined = ingredient.writtenName.replacingOccurrences(of: joinedFood, with: ",\(joinMark)", options: [.regularExpression, .caseInsensitive])
        if let foods = freshThenDried(clauses(of: joined), of: ingredient, withPlainNamed: withPlainNamed) { return foods }
        let first = IngredientWordMatcher.words(in: clauses(of: joined).first ?? "")
        let isAllFood = clauses(of: joined).filter { $0.first == joinMark }.map(withoutMark).allSatisfy { isPlaced($0, beside: first) }
        return foodsApart(isAllFood ? clauses(of: joined.replacingOccurrences(of: String(joinMark), with: " ")) : written, of: ingredient, withPlainNamed: withPlainNamed)
    }

    /// Whether a joined part is a food that lists, or says only how to prepare or serve the one before. Apart, one that isn't known, or is read
    /// as a kind of the dried food, would be lost: "plus 50g walnuts and 2 tbsp dukkah".
    private static func isPlaced(_ clause: String, beside food: [String]) -> Bool {
        let words = IngredientWordMatcher.words(in: clause)
        return (namesAnotherFood(clause) && !isKind(words, of: food)) || sameFoodWords.isSuperset(of: words) || isMoreOfTheSame(clause)
    }

    /// "Extra to serve", "more for sprinkling".
    private static func isMoreOfTheSame(_ clause: String) -> Bool {
        chunks(of: clause).allSatisfy { ["extra", "more"].contains($0.lowercased()) }
    }

    /// A dried amount in brackets is a swap for the fresh one: "1 tbsp fresh thyme (1 tsp dried)".
    private static let driedAside = #"\([^)]*\b(?:dried|dry|ground|powder(?:ed)?)\b"#
    /// Said of a fresh food and not of its dried form: "1 thumb peeled ginger", "flat-leaf parsley".
    private static let undriedWords = pieceUnits.union(["fresh", "frozen", "canned", "tinned", "jarred", "peeled", "flat", "curly"])
    /// Anywhere after the fresh food, these make the dried one a swap: "1 tsp dried, if you can't get fresh", "or if unavailable, 1 tsp dried".
    private static let swapWords = insteadWords.union(choiceWords).union(["or", "if", "alternative", "alternatively", "not", "works"])
    /// The cook buys one of the two, whichever comes first: "1 tsp dried, 1 tbsp fresh, whichever you have".
    private static let choiceWords: Set<String> = ["choice", "either", "pick", "whichever"]
    /// "Sliced / 1 tsp dried", not the one in "1/2 tsp dried".
    private static let slashBetweenFoods = #"(?<![\d\s])\s*/|/\s*(?![\s\d])"#

    /// "Fresh mint", "dried mint" and each food after them for "fresh mint plus 1 tsp dried", where "dried" goes back to the food before it.
    /// nil when the dried one has no amount or stands in for the fresh, or a joined part would be lost.
    private static func freshThenDried(_ parts: [String], of ingredient: Ingredient, withPlainNamed: Bool) -> [Ingredient]? {
        let jarWords = dryWords.union(gingerJarWords), words = parts.map { IngredientWordMatcher.words(in: $0) }
        guard let index = words.firstIndex(where: { !jarWords.isDisjoint(with: $0) }), index > 0,
              ingredient.writtenName.range(of: driedAside, options: [.regularExpression, .caseInsensitive]) == nil,
              swapWords.isDisjoint(with: words.dropFirst().joined()), parts[index].range(of: slashBetweenFoods, options: .regularExpression) == nil,
              zip(parts, words).prefix(index).dropFirst().allSatisfy({ part, said in
                  sameFoodWords.union(["fresh"]).isSuperset(of: said) || (part.first != joinMark && !namesAnotherFood(part))
              }) else { return nil }
        let said = chunks(of: withoutMark(parts[index]))
        guard let amount = said.first.map(IngredientLineParser.parse), amount.quantity > 0 else { return nil }
        let fresh = food(in: parts[0], without: prepWords.union(cutWords).union(undriedWords).union(besideFoodWords))
        let known = jarWords.union(cutWords).union(prepWords), freshKeys = Set(fresh.flatMap(IngredientWordMatcher.words).map(EnglishPlural.singular))
        let dried = IngredientWordMatcher.words(in: amount.name).filter { $0 != "of" }
        let named = dried.filter { !known.contains($0) }
        guard freshKeys.isSuperset(of: named.map(EnglishPlural.singular)) else { return nil }
        // As written, or "dried" and "leaves" on either side of the food they go back to.
        let ownWords = named.isEmpty ? dried.filter { !cutWords.contains($0) } + fresh + dried.filter(cutWords.contains) : food(in: amount.name, without: ["of"])
        let dry = Ingredient(baseQuantity: amount.quantity, unit: amount.unit, name: ownWords.joined(separator: " "))
        let joined = said.dropFirst() + parts[(index + 1)...].filter { $0.first == joinMark }.map(withoutMark)
        guard isDried(dry, withPlainNamed: withPlainNamed), joined.allSatisfy({ isPlaced($0, beside: dried + fresh) }) else { return nil }
        // What follows is read as it is after any dried food.
        let rest = said.dropFirst() + parts[(index + 1)...].map(withoutMark)
        let line = dry.renamed(([dry.name] + rest).joined(separator: ", "))
        return [ingredient.renamed(parts[..<index].map(withoutMark).joined(separator: ", "))] + (foodsApart(in: line, withPlainNamed: withPlainNamed) ?? [line])
    }

    private static func withoutMark(_ clause: String) -> String {
        clause.replacingOccurrences(of: String(joinMark), with: "").trimmed
    }

    private static func clauses(of line: String) -> [String] {
        line.split { ",()".contains($0) }.map { String($0).trimmed }.filter { !$0.isEmpty }
    }

    private static func foodsApart(_ parts: [String], of ingredient: Ingredient, withPlainNamed: Bool) -> [Ingredient]? {
        // The kinds may be a list: "dried fruit, such as apricots, dates and figs".
        guard parts.count > 1, withoutKind(ingredient.writtenName) == ingredient.writtenName,
              (withPlainNamed ? swapWords : choiceWords).isDisjoint(with: IngredientWordMatcher.words(in: ingredient.writtenName)) else { return nil }
        let first = IngredientWordMatcher.words(in: parts[0])
        let isMore = parts.enumerated().map { index, part in
            index > 0 && !isKind(IngredientWordMatcher.words(in: part), of: first) && namesAnotherFood(part)
        }
        // "Cherries, cranberries, or raisins" is a choice of them all.
        let isChoice = parts.indices.dropFirst(2).contains { isMore[$0 - 1] && IngredientWordMatcher.words(in: parts[$0]).first == "or" }
        guard let second = isMore.firstIndex(of: true), !isChoice else { return nil }
        let dried = ingredient.renamed(parts[..<second].joined(separator: ", "))
        guard isDried(dried, withPlainNamed: withPlainNamed) else { return nil }
        // A note after another food is about that one: "dried chilli, 2 cloves garlic, crushed".
        let others = parts.indices[second...].reduce(into: [String]()) { foods, index in
            if isMore[index] { foods += chunks(of: parts[index]) } else { foods[foods.count - 1] += ", " + parts[index] }
        }
        let plain = food(in: parts[0], without: dryWords.union(gingerJarWords).union(prepWords).union(cutWords))
        return [dried] + others.map { food in
            let read = IngredientLineParser.parse(food)
            let words = IngredientWordMatcher.words(in: String(read.name.prefix { $0 != "," }))
            let isSameFresh = words.contains("fresh") && words.allSatisfy { freshHerbWords.contains($0) || pieceUnits.contains($0) || isUnit($0) || $0.allSatisfy(\.isNumber) }
            return Ingredient(baseQuantity: read.quantity, unit: read.unit, name: isSameFresh ? "fresh " + plain.joined(separator: " ") : read.name)
        }
    }

    /// What may stand beside "fresh" and leave it the same herb: "2 tbsp chopped fresh", "4 fresh sprigs".
    private static let freshHerbWords = cutWords.union(prepWords).union(["fresh", "of", "optional", "small", "medium", "large", "sprig", "sprigs"])
    /// These say the second food stands in for the first: "1 tbsp fresh to replace", "1 tbsp fresh for each tsp dried".
    private static let insteadWords: Set<String> = ["each", "every", "instead", "replace", "substitute", "swap"]

    /// The foods of a note, without what they're for: "50 g walnuts" and "honey" for "50 g walnuts and honey, to serve".
    private static func chunks(of note: String) -> [String] {
        let split = note.replacingOccurrences(of: #"\s(?:to(?!\s*\d)|for)\s.*$"#, with: "", options: [.regularExpression, .caseInsensitive])
            .replacingOccurrences(of: #"\b(?:and|plus)\b|&"#, with: "\n", options: [.regularExpression, .caseInsensitive])
        return split.components(separatedBy: "\n").map { withPlainAmount($0.trimmed) }.filter { !$0.isEmpty }
    }

    /// Beside a second food, these say how much of it or how it's prepared: "plus two tbsp fresh", "toasted almonds".
    private static let besideFoodWords: Set<String> = [
        "of", "to",
        "large", "medium", "small", "whole", "toasted", "roasted", "unsalted",
    ]
    /// Sold dried by their plain name, which the catalogue lacks.
    private static let driedByName: Set<String> = ["currant", "prune", "raisin", "sultana"]

    private static let numberWords = ["a": 1, "an": 1, "one": 1, "two": 2, "three": 3, "four": 4, "five": 5, "six": 6]

    /// "2 tbsp fresh" for "two tbsp fresh" and "walnuts" for "a few walnuts", as the parser reads an amount.
    static func withPlainAmount(_ food: String) -> String {
        let said = food.replacingOccurrences(of: #"^(?:(?:about|some|extra|a few)\s+)+"#, with: "", options: [.regularExpression, .caseInsensitive])
            .replacingOccurrences(of: #"^half\s+(?:of\s+)?an?\s+"#, with: "½ ", options: [.regularExpression, .caseInsensitive])
        let words = said.split(separator: " ", maxSplits: 1)
        guard words.count == 2, let number = numberWords[words[0].lowercased()] else { return said }
        // "A large handful": the parser would leave "large" in the name.
        let food = words[1].replacingOccurrences(of: #"^(?:small|medium|large|big)\s+(?=(?:handful|bunch|pinch)\b)"#, with: "", options: [.regularExpression, .caseInsensitive])
        return "\(number) \(food)"
    }

    /// Whether a note is more to buy: "and 2 tbsp fresh", "50 g walnuts and honey", "plus 1 tbsp fresh to serve". Any word it can't place
    /// makes it a note.
    static func namesAnotherFood(_ note: String) -> Bool {
        guard insteadWords.isDisjoint(with: IngredientWordMatcher.words(in: note)) else { return false }
        let foods = chunks(of: note).map { chunk -> [String] in
            let words = IngredientWordMatcher.words(in: chunk).filter { !$0.contains(where: \.isNumber) && !besideFoodWords.contains($0) && !sameFoodWords.contains($0) }
            // Alone, "cloves" are the spice, not a unit.
            return words.count > 1 ? words.filter { !isUnit($0) } : words
        }
        return !foods.isEmpty && foods.allSatisfy { words in
            let food = words.filter { $0 != "fresh" }
            return isKnownFood(food) || (words.contains("fresh") && cutWords.union(chillies).isSuperset(of: food))
        }
    }

    private static func isUnit(_ word: String) -> Bool {
        UnitConversion.unitSynonyms[RecipeShoppingList.canonicalUnitKey(word)] != nil
    }

    /// Whether the catalogue has `words` as a food, one or several of it.
    static func isKnownFood(_ words: [String]) -> Bool {
        let joined = words.joined(separator: " "), singular = (words.dropLast() + words.suffix(1).map(EnglishPlural.singular)).joined(separator: " ")
        return [IngredientNormalizer.strictFoodKey(joined), joined, singular, singular + "s"].contains { FoodsList.categoryByFood[$0] != nil }
            || fruitAndMushrooms.union(driedByName).contains(singular)
    }
}

/// Meat sold ready minced, another thing to buy than the cut. It lists as "Ground Beef", the catalogue's name for it.
/// Here and not in `extractMainName`, whose words the kitchen matches on: "minced beef" at home would meet "minced chicken".
enum SoldMinced {
    private static let minced = "minced"
    /// Closed on purpose: the cook minces prawns, anchovies, bacon and a chicken breast.
    static let meats: Set<String> = [
        "beef", "pork", "lamb", "chicken", "turkey", "veal", "venison", "bison", "duck", "goat", "mutton", "meat",
    ]
    private static let joiners: Set<String> = ["and", "or"]
    /// What else may stand before the meat: "lean minced beef" is listed as mince already.
    private static let otherWords = IngredientDescriptors.degrees.union(["fresh", "frozen", "raw", "lean", "extra", "fat"])

    /// "Ground Beef" for "minced beef" and "beef, finely minced"; nil for any other food.
    static func name(of ingredient: Ingredient) -> String? {
        let parts = ingredient.name.lowercased().split { ",()".contains($0) }
            .map { $0.split { $0.isWhitespace || "-–".contains($0) }.map(String.init) }
        let words = (parts.first ?? []).filter { !otherWords.contains($0) && !$0.hasSuffix("%") }
        let food = words.filter { $0 != minced }
        let foodWords = food.flatMap { $0.split { "/&".contains($0) }.map(String.init) }
        guard let first = foodWords.first, meats.contains(first), meats.union(joiners).isSuperset(of: foodWords) else { return nil }
        // Straight after the meat: "chicken, cooked, minced" is what's left of a roast.
        let note = parts.dropFirst().first ?? []
        let isMincedByNote = note.contains(minced) && note.allSatisfy { $0 == minced || otherWords.contains($0) }
        // "Chicken and minced pork" isn't minced chicken.
        guard words.first == minced || words.last == minced || isMincedByNote else { return nil }
        return "Ground " + food.joined(separator: " ").capitalized
    }
}

/// Pickled food is a jar, another thing to buy than the fresh: it keeps the "pickled" that a buy name drops from a note.
enum SoldPickled {
    private static let pickled = "pickled"
    /// What the note may add. "Pickled in vinegar" is the cook's own work, and "pickled or fresh" is either.
    static let noteWords: Set<String> = [
        pickled, "and", "drained", "rinsed", "sliced", "chopped", "diced", "finely", "roughly", "thinly", "optional",
    ]
    private static let otherFoodOpeners: Set<String> = ["and", "or", "with", "plus"]

    /// After the note: something else will do ("or fresh"), or the cook makes it ("see recipe below").
    private static func saysNoJar(_ part: [String]) -> Bool {
        part.first == "or" || !homemadeWords.isDisjoint(with: part)
    }
    private static let homemadeWords: Set<String> = ["recipe", "below", "above", "homemade"]

    /// "Pickled Onions" for "onions, pickled", as "pickled onions" is listed; nil for any other food, or one the cook
    /// pickles ("sliced and pickled").
    static func name(of ingredient: Ingredient) -> String? {
        guard foodAndLaterNotes(in: ingredient.name) != nil else { return nil }
        let plain = IngredientNormalizer.normalize(ingredient.mainIngredientName)
        guard !plain.isEmpty else { return nil }
        return "Pickled \(plain)"
    }

    /// The words of "onions" in "onions, pickled, to serve", and of each note after its "pickled"; nil when `name` doesn't
    /// read as a jar.
    static func foodAndLaterNotes(in name: String) -> (food: [String], notes: [[String]])? {
        let parts = name.replacingOccurrences(of: SoldInTins.andSigns, with: " and ", options: .regularExpression)
            .split { ",()".contains($0) }.map { IngredientWordMatcher.words(in: String($0)) }
        guard parts.count > 1, parts[1].first == pickled, noteWords.isSuperset(of: parts[1]),
              otherFoodOpeners.isDisjoint(with: parts[0]), !parts[0].contains(pickled),
              !parts[2...].contains(where: saysNoJar) else { return nil }
        return (parts[0], Array(parts[2...]))
    }
}

/// The size of a piece ("2cm piece fresh ginger", "thumb-sized piece of ginger"), which isn't part of the food's name.
enum PieceSize {
    /// Fresh ginger goes without its "piece" too, so its lines add up.
    private static let ofGinger = #"^(?:(?:cm|mm|inch(?:es)?|thumbs?|knobs?|pieces?|sized?|of|small|medium|large|big)\b|[\d./½¼¾⅓⅔\s"”″–-])+(?=(?:(?:fresh|dried|\#(SeasoningLine.cutsOfFresh))\s+)*(?:root\s+)?ginger(?:\s+root)?\s*(?:[,;&+(]|$))"#
    /// Other food is "piece of": cut pumpkin keeps less long than a whole one.
    private static let ofCutFood = #"^[\d./½¼¾⅓⅔\s–-]+(?:cm|mm|inch(?:es)?)[\s-]+(?:(?:thick|long|wide)\s+)?(?:piece|slice|chunk|cube|strip|wedge|length|round)s?\s+(?:of\s+)?(?=\p{L})"#
    /// "cm piece of ginger", or "cm/2in piece of ginger", as the import saves "5cm piece of ginger" with an amount of 5.
    private static let withoutItsNumber = #"^[cm]m(?:\s*/\s*[\d./]+\s*in(?:ch(?:es)?)?)?\s+(?=\p{L})"#

    static func removed(from saved: Ingredient) -> Ingredient {
        let ingredient = withNumberInName(saved)
        let name = ingredient.writtenName.trimmed
        if let size = name.range(of: ofGinger, options: [.regularExpression, .caseInsensitive]) {
            let ginger = ingredient.renamed(String(name[size.upperBound...]))
            // "1-inch piece ginger, 200g rice" is saved with no amount: one piece, which lists beside the rice. Alone it stays as it was.
            guard ingredient.baseQuantity == 0, name[size].contains(where: \.isNumber) else { return ginger }
            let piece = ginger.withAmount(1, unit: "")
            return FoodsBesideGarlic.foodsApart(in: piece) == nil ? ginger : piece
        }
        guard let size = name.range(of: ofCutFood, options: [.regularExpression, .caseInsensitive]) else { return ingredient }
        return ingredient.renamed("piece of " + name[size.upperBound...])
    }

    /// Whether `written` opens with ginger measured as only the root is, by its unit or by the size `removed` took from `saved`: the
    /// caller then says "fresh", so a line of several foods doesn't take it for the jar.
    static func isRootGinger(_ written: Ingredient, savedAs saved: Ingredient) -> Bool {
        guard written.name.range(of: #"^(?:peeled\s+)?ginger\b(?!\#(SoldDried.jarAside))"#, options: [.regularExpression, .caseInsensitive]) != nil else { return false }
        return SeasoningLine.gingerUnits.contains(RecipeShoppingList.canonicalUnitKey(written.unit))
            || withNumberInName(saved).writtenName.trimmed.range(of: ofGinger, options: [.regularExpression, .caseInsensitive]) != nil
    }

    /// One "5cm piece of ginger" for 5 of "cm piece of ginger", and one "2% milk" for 2 of "% milk": the number is a size or a
    /// percentage, not how many to buy.
    private static func withNumberInName(_ saved: Ingredient) -> Ingredient {
        let name = saved.writtenName.trimmed
        guard saved.baseQuantity > 0, saved.unit.trimmed.isEmpty else { return saved }
        let number = String(format: "%g", saved.baseQuantity)
        if name.hasPrefix("%") { return saved.renamed(number + name).withAmount(1, unit: "") }
        // "1 1/2% milk" is saved as 1 of "1/2% milk", which is another milk.
        if name.range(of: #"^\d/\d+\s*%"#, options: .regularExpression) != nil { return saved.renamed("\(number) \(name)").withAmount(1, unit: "") }
        guard let size = name.range(of: withoutItsNumber, options: [.regularExpression, .caseInsensitive]) else { return saved }
        return saved.renamed("\(number)cm \(name[size.upperBound...])").withAmount(1, unit: "")
    }
}

/// Food sold fresh and in tins, in two aisles: the tin keeps the "canned" that a buy name drops. Other tinned food keeps
/// its plain name: canned chickpeas and tomato sauce have an aisle of their own already.
enum SoldInTins {
    private static let tinWords: Set<String> = ["canned", "tinned"]
    /// Where the plain name would send the cook for a tin; "Other" is nowhere at all ("Grass Jelly").
    private static let wrongAisles: Set<String> = ["Produce", "Seafood", "Meat", "Poultry", "Other"]
    /// Said beside "canned", either will do.
    private static let otherForms: Set<String> = ["fresh", "frozen"]
    /// What leads to another food in a name, or says there's no tin ("not canned").
    private static let otherFoodOpeners: Set<String> = ["and", "or", "with", "plus", "in", "not"]
    /// "And" said with a sign, but not the slash of "1/2".
    static let andSigns = #"[&+]|(?<!\d)/|/(?!\d)"#
    /// How the food in a tin is cut, said before the tin or beside it ("tomatoes, chopped, canned").
    private static let cutWords = FreshCut.words.union(["peeled", "crushed", "flaked"]).subtracting(["optional"])
    /// What a note after the name may say of a tin ("sweetcorn, tinned and drained").
    private static let noteWords: Set<String> = tinWords.union(cutWords).union(["drained", "undrained", "rinsed"])
        .subtracting(["in", "into", "or"])
    /// What food comes in a tin with, after "in" ("canned in its own juice"). `CategoryClassifier` reads fish with no "canned" by it too.
    static let packingWords: Set<String> = [
        "its", "their", "own", "natural", "light", "heavy", "extra", "virgin",
        "olive", "sunflower", "vegetable", "soybean", "rapeseed", "canola", "oil", "spring", "salted",
        "water", "brine", "fruit", "juice", "juices", "syrup", "tomato", "sauce", "or", "and", "drained", "undrained", "rinsed",
    ]

    /// "can", "tin of" or "tins (400g)" before a food, but not before a tool, a verb or a second amount ("can opener", "tin or jar of").
    private static let openingTin = #"^\s*(?:(?:small|medium|large|big)\s+)?(?:can|tin)s?\s++(?:of\s++)?+(?:\([^)\d]*\d[^)]*\)\s*+)?+(?!(?:foil|openers?|liners?|canned|tinned|"#
        + #"be|add|also|swap|use|sub|substitute|or|and|each|per|plus|to|for|in|with|from|size|about|approx|approximately|x)\b)(?=\p{L})"#

    /// Where "Can Beer" and "Can Whipped Cream" read right as written, and the milks sold there that only keep in a tin.
    private static let aislesLeftAsWritten: Set<String> = ["Beverages", "Dairy & Eggs", "Oils & Fats"]
    private static let tinnedMilks: Set<String> = ["condensed", "evaporated"]
    /// Dough sold chilled in a can, which keeps for weeks at most, not a tin's year.
    private static let chilledDoughs: Set<String> = ["biscuit", "croissant", "dough", "roll", "refrigerated"]

    /// "canned chopped tomatoes" for 400 g of "tin chopped tomatoes", what's left of a line whose amount was the tin's weight; any
    /// other line as it is. Food whose buy name drops "canned" is "tinned", which it keeps: plain "Black Beans" may be dried, and
    /// plain "Condensed Milk" has an open tin's date.
    static func readingTin(_ ingredient: Ingredient) -> Ingredient {
        let name = ingredient.writtenName
        guard let tin = name.range(of: openingTin, options: [.regularExpression, .caseInsensitive]) else { return ingredient }
        let food = String(name[tin.upperBound...])
        let plain = IngredientNormalizer.normalize(IngredientNameFormatter.extractMainName(food))
        guard chilledDoughs.isDisjoint(with: IngredientWordMatcher.words(in: plain).map(EnglishPlural.singular)),
              // "Can fresh or frozen corn" may be neither tinned nor kept in a cupboard.
              otherForms.isDisjoint(with: IngredientWordMatcher.words(in: String(food.prefix { $0 != "," }))) else { return ingredient }
        if filesInAWrongAisle(plain) || LiquidStock.isNamed(in: plain) { return ingredient.renamed("canned " + food) }
        guard !aislesLeftAsWritten.contains(CategoryClassifier.categorize(plain))
                || !tinnedMilks.isDisjoint(with: IngredientWordMatcher.words(in: plain)) else { return ingredient }
        return ingredient.renamed("tinned " + food)
    }

    /// "Canned Whole Tomatoes" for "canned whole tomatoes, drained"; nil for any other food, for "fresh or canned", or
    /// when it's counted in cans, which says so already. "Canned" for a note's "tinned" too; "tinned tomatoes" already
    /// keeps its word and its aisle.
    static func name(of ingredient: Ingredient) -> String? {
        guard RecipeShoppingList.canonicalUnitKey(ingredient.unit) != "can",
              !tinWords.isDisjoint(with: IngredientWordMatcher.words(in: ingredient.name)) else { return nil }
        let plain = IngredientNormalizer.normalize(ingredient.mainIngredientName)
        guard !plain.isEmpty, comesInATin(plain, in: ingredient.name),
              // Its plain name is the carton, which keeps for days.
              filesInAWrongAisle(plain) || LiquidStock.isNamed(in: plain) else { return nil }
        return "Canned \(plain)"
    }

    /// "Tuna In Oil" for "tuna (packed in oil)", whose buy name drops the note, and for "oil-packed tuna", so the two add up.
    /// "Tuna" for "tuna in oil, chilled". nil when the buy name is right already, or when it's counted in cans.
    static func packedFishName(of ingredient: Ingredient) -> String? {
        guard RecipeShoppingList.canonicalUnitKey(ingredient.unit) != "can" else { return nil }
        let plain = IngredientNormalizer.normalize(ingredient.mainIngredientName)
        if let fresh = CategoryClassifier.freshFishName(for: plain, in: ingredient.name) { return fresh }
        guard !CategoryClassifier.isTinnedFish(plain) || IngredientWordMatcher.words(in: plain).contains("packed") else { return nil }
        return CategoryClassifier.tinnedFishName(in: ingredient.name)
    }

    /// The food decides, too, not only what it's packed in: "Tuna In Olive Oil" would file with the oils.
    private static func filesInAWrongAisle(_ plain: String) -> Bool {
        // "Quail eggs" are with the fresh eggs, where the cook finds no tin.
        if AnimalNamedFood.withoutAnimal(plain).lowercased() != plain.lowercased() { return true }
        // Its aisle is the fresh or dry food's: "Canned Ginger" isn't with the ginger.
        return PlainFoodAisle.aisle(of: IngredientWordMatcher.words(in: plain)) != nil || [plain, CategoryClassifier.foodInTin(plain.lowercased())].contains { wrongAisles.contains(CategoryClassifier.categorize($0)) }
    }

    /// Whether the food's name in `line`, or the note after it, says `buyName` is in a tin. In "beef mince and canned
    /// tomatoes" and "canned tomatoes and beef mince" the tin holds the tomatoes, and the buy name is the beef.
    private static func comesInATin(_ buyName: String, in line: String) -> Bool {
        let parts = line.replacingOccurrences(of: andSigns, with: " and ", options: .regularExpression)
            .split { ",()".contains($0) }.map { IngredientWordMatcher.words(in: String($0)) }
        guard let food = parts.first, otherForms.isDisjoint(with: food) else { return false }
        if let tin = food.firstIndex(where: tinWords.contains) {
            guard otherFoodOpeners.isDisjoint(with: food[..<tin]) else { return false }
            let afterTin = food[(tin + 1)...]
            guard let opener = afterTin.firstIndex(where: otherFoodOpeners.contains) else { return true }
            return !Set(afterTin[..<opener]).isDisjoint(with: IngredientWordMatcher.words(in: buyName))
        }
        let notes = parts.dropFirst()
        guard otherForms.isDisjoint(with: parts.joined()), otherFoodOpeners.isDisjoint(with: withoutPacking(food)),
              let tin = notes.firstIndex(where: { !tinWords.isDisjoint(with: $0) }) else { return false }
        // Later in the line, the tin may be another food's ("onions, diced, canned, chopped tomatoes"), so every note has to fit.
        let saysOnlyThisFood = tin == notes.startIndex
            || notes[..<tin].allSatisfy(cutWords.isSuperset) && notes[(tin + 1)...].allSatisfy(noteWords.isSuperset)
        return saysOnlyThisFood && noteWords.isSuperset(of: withoutPacking(notes[tin]))
    }

    /// "canned" for "canned in its own juice"; `words` as they are when another food may follow the "in".
    private static func withoutPacking(_ words: [String]) -> ArraySlice<String> {
        guard let opener = words.firstIndex(of: "in"), packingWords.isSuperset(of: words[(opener + 1)...]) else { return words[...] }
        return words[..<opener]
    }
}

/// How a recipe says a vegetable sold whole is cut.
private enum FreshCut {
    /// Closed on purpose: "roasted" is a jar, "frozen" a bag, and any other food is one more thing to buy.
    static let words = Set([
        "fresh", "whole", "and", "or", "chopped", "diced", "sliced", "cubed", "julienned", "halved", "quartered", "cut",
        "into", "in", "half", "thin", "thick", "lengthways", "lengthwise", "strips",
        "slices", "squares", "cubes", "chunks", "pieces", "rings", "cm", "inch", "trimmed", "washed", "removed", "divided",
        "optional",
    ]).union(IngredientDescriptors.degrees)
    /// A jar or a frozen bag. `withoutUseNotes` drops these, so they're read from the line as written.
    private static let keptWords: Set<String> = ["drained", "undrained", "jarred", "rinsed", "thawed", "defrosted"]

    /// The words of `written` but its use ("to serve") and how it's packed; nil for a jar or a frozen bag.
    static func words(of written: String) -> [String]? {
        guard keptWords.isDisjoint(with: IngredientWordMatcher.words(in: written)) else { return nil }
        return IngredientWordMatcher.words(in: IngredientNameFormatter.withoutUseNotes(written))
            .filter { !IngredientDescriptors.packing.contains($0) }
    }
}

/// Onions and carrots are sold whole, so a recipe that measures cut ones in cups needs a number of them. Weighed ones keep
/// their weight: shops sell them loose by the kilo and in bags.
enum CutVegetable {
    private struct Kind {
        let names: Set<String>
        /// Said before the name alone. No "small" or "baby": a cup of those is several.
        let coloursAndSizes: Set<String>
        /// How many fill a cup once cut.
        let perCup: Double
    }

    private static let kinds = [
        // A cup of chopped onion is about one of 150 g (`NutritionDatabase`).
        Kind(names: ["onion", "onions"], coloursAndSizes: ["red", "white", "yellow", "brown", "large", "medium"], perCup: 1),
        // A cup of chopped carrot is about 128 g (USDA FoodData Central), and a carrot 80 g (`NutritionDatabase`).
        Kind(names: ["carrot", "carrots"], coloursAndSizes: ["large", "medium"], perCup: 1.6),
    ]
    /// A little over a whole one still takes no extra.
    private static let spare = 0.25
    /// "Onion rings" are another food, and a cup of whole ones is several.
    private static let cutWords = FreshCut.words
        .union(["peeled", "minced", "grated", "shredded"]).subtracting(["rings", "whole"])

    /// Straight after the name they're what is listed: "Carrot Strips 3" would read as three strips.
    private static let pieces: Set<String> = ["strips", "slices", "squares", "cubes", "chunks", "pieces"]

    /// Whole ones that fill `cups` once cut, never below one; nil when `written` is another food, not fresh, or not in cups.
    /// The hair off keeps a scaled 1.2500001 cups at one onion.
    static func count(filling cups: Double, unitKey: String, of written: String) -> Int? {
        guard unitKey == "cup", let kind = freshKind(written) else { return nil }
        return ShoppingListModel.wholeQuantity((cups * kind.perCup - spare - 0.001).rounded(.up), unit: "")
    }

    private static func freshKind(_ written: String) -> Kind? {
        guard let words = FreshCut.words(of: written) else { return nil }
        return kinds.first { kind in
            guard let name = words.firstIndex(where: kind.names.contains) else { return false }
            let after = words[(name + 1)...]
            if let next = after.first, pieces.contains(next) { return false }
            return words[..<name].allSatisfy { kind.coloursAndSizes.contains($0) || cutWords.contains($0) }
                && after.allSatisfy { cutWords.contains($0) || $0.first?.isNumber == true }
        }
    }
}

/// Bell peppers are sold whole, so a recipe that weighs them needs a number of them.
enum BellPepper {
    /// One bell pepper in `NutritionDatabase`.
    private static let grams = 120.0
    private static let gramsByUnit: [String: Double] = [
        "g": 1, "kg": UnitConversion.Weight.gramsPerKg, "oz": UnitConversion.Weight.gramsPerOunce,
        "lbs": UnitConversion.Weight.gramsPerPound,
    ]
    /// Peppers vary in size, so one a little over 120 g still does: 125 g a dinner isn't two each.
    private static let spare = 0.25
    private static let cutWords = FreshCut.words.union(["seeded", "deseeded", "de", "cored", "stemmed", "seeds", "stalk", "stem", "core"])
    /// Said before the name alone: after it, "orange" is a fruit and "3 small" a count of its own.
    private static let coloursAndSizes: Set<String> = ["red", "green", "yellow", "orange", "large", "medium", "small"]

    /// Whole peppers weighing `amount`, never below one; nil when `written` isn't fresh bell pepper or has no weight.
    /// The hair off keeps a scaled 990.0000001 g at 8 peppers.
    static func count(weighing amount: Double, unitKey: String, of written: String) -> Int? {
        guard let unitGrams = gramsByUnit[unitKey], isFresh(written) else { return nil }
        return ShoppingListModel.wholeQuantity((amount * unitGrams / grams - spare - 0.001).rounded(.up), unit: "")
    }

    private static func isFresh(_ written: String) -> Bool {
        guard let words = FreshCut.words(of: written),
              let pepper = words.firstIndex(where: { $0 == "pepper" || $0 == "peppers" }),
              pepper > 0, words[pepper - 1] == "bell" else { return false }
        func saysCut(_ word: String) -> Bool { cutWords.contains(word) || word.first?.isNumber == true }
        return words[..<(pepper - 1)].allSatisfy { coloursAndSizes.contains($0) || saysCut($0) }
            && words[(pepper + 1)...].allSatisfy(saysCut)
    }
}

/// Most recipes count garlic in cloves, so one that weighs it, measures it by the inch or names it by the clove ("3 garlic
/// cloves") is counted in them too: one thing to buy.
enum GarlicClove {
    static let unit = "clove"
    /// A whole bulb, called a head as `FreshHerb.bunch` is a bunch: one spelling, so they add up.
    private static let head = "head"
    static let cloveWords: Set<String> = ["clove", "cloves"]
    static let headWords: Set<String> = ["head", "heads", "bulb", "bulbs"]
    /// What fresh garlic at home may be called. Closed on purpose, as `withGarlic` says.
    private static let homeWords = cloveWords.union(headWords).union(["garlic", "of", "whole", "peeled", "fresh", "large"])
    /// One clove in `NutritionDatabase`.
    private static let grams = 5.0
    /// A little over a whole one still takes no extra.
    private static let spare = 0.25

    /// "Garlic" for "peeled garlic cloves", "garlic bulb" or a weight of "whole garlic"; nil for any other food or kind, and for
    /// "1 whole garlic", which doesn't say it's a head.
    static func name(of ingredient: Ingredient) -> String? {
        let measured = ingredient.unit.trimmed.isEmpty ? countedUnit(of: ingredient) != nil : isFreshUnit(ingredient.unit)
        return measured && isFresh(ingredient) ? "Garlic" : nil
    }

    /// "5g garlic powder" for "5g garlic (powder)", so a line of several foods can lose its brackets and still say which garlic to buy.
    /// By weight or the spoonful alone: cloves are fresh, however the cook cuts them ("3 cloves garlic (ground)").
    static func sayingKindBesideGarlic(_ line: String) -> String {
        guard line.contains("("), line.localizedCaseInsensitiveContains("garlic") else { return line }
        let measure = #"g|gr|grams?|grammes?|kg|kilos?|oz|ounces?|lbs?|pounds?|tsp|teaspoons?|tbsp|tablespoons?"#
        let said = [("(?:finely )?(?:powder(?:ed)?|ground)", "garlic powder"), ("granul(?:es|ated)", "garlic granules"),
                    ("(?:dried|dry|dehydrated)(?:,? (?:minced|chopped|sliced|flakes))?", "dried garlic"),
                    ("(black|frozen|pickled)", "$1 garlic")]
        return said.reduce(line) { line, kind in
            line.replacingOccurrences(of: #"(?<=[\d\s](?:\#(measure))\.?\s{1,3}(?:of\s{1,3})?)garlic\s*\(\s*\#(kind.0)\s*\)"#, with: kind.1,
                                      options: [.regularExpression, .caseInsensitive])
        }
    }

    /// Not "1 jar" or "1 bag": that's cloves already peeled.
    private static func isFreshUnit(_ unit: String) -> Bool {
        let unitKey = RecipeShoppingList.canonicalUnitKey(unit)
        return unitKey == "inch" || SpoonfulCover.garlicUnits.contains(unitKey) || UnitConversion.getUnitType(unitKey) != .none
    }

    /// `kitchenKeys` (`sameFoodKey`) with garlic among them when "Garlic Cloves" or "Garlic Bulb" is at home. One way only: "Garlic Cloves" to
    /// buy may be drained or roasted ones, whose kind the name drops, and garlic at home must not hide those.
    static func withGarlic(_ kitchenKeys: Set<String>) -> Set<String> {
        let hasGarlic = kitchenKeys.contains { key in
            key.contains("garlic") && homeWords.isSuperset(of: IngredientWordMatcher.words(in: key))
        }
        return hasGarlic ? kitchenKeys.union(["garlic"]) : kitchenKeys
    }

    /// What the food itself is counted in; nil when only a note beside it says ("garlic (about 3 cloves)"), or when it may be
    /// either: "12 garlic bulb cloves" aren't 12 heads. "Head of garlic cloves" is a head.
    private static func countedUnit(of ingredient: Ingredient) -> String? {
        let words = IngredientWordMatcher.words(in: ingredient.mainIngredientName)
        let saysClove = !cloveWords.isDisjoint(with: words)
        guard let headIndex = words.firstIndex(where: headWords.contains) else { return saysClove ? unit : nil }
        let isHead = !saysClove || words[(headIndex + 1)...].first == "of"
        return isHead ? head : nil
    }

    /// `FreshCut.words` is nil for a jar or a frozen bag, which `isOrdinaryGarlic` can't see.
    private static func isFresh(_ ingredient: Ingredient) -> Bool {
        // First, because every food comes through here and the checks after it read the whole line.
        ingredient.name.lowercased().contains("garlic")
            && FreshCut.words(of: ingredient.name) != nil && SpoonfulCover.isOrdinaryGarlic(ingredient)
    }

    /// Cloves in `amount`, or heads when that's what it counts, never below one; nil when it isn't ordinary fresh garlic, or not
    /// by weight, the inch, the clove or the head. A clove is about an inch long. The hair off keeps a scaled 6.2500001 g at one clove.
    static func count(in amount: Double, unitKey: String, of ingredient: Ingredient) -> (quantity: Int, unit: String)? {
        guard isFresh(ingredient) else { return nil }
        let cloves: Double
        if UnitConversion.getUnitType(unitKey) == .weight {
            cloves = UnitConversion.convertWeight(value: amount, from: unitKey, to: "g") / grams
        } else if unitKey == "inch" {
            cloves = amount
        } else if ingredient.unit.trimmed.isEmpty, let counted = countedUnit(of: ingredient) {
            // Counted already, so they round as "3 cloves" of "garlic" do.
            return (ShoppingListModel.wholeQuantity(amount, unit: counted), counted)
        } else {
            return nil
        }
        return (ShoppingListModel.wholeQuantity((cloves - spare - 0.001).rounded(.up), unit: unit), unit)
    }
}

/// What a recipe says to use without garlic ("3 garlic cloves or 1 tsp garlic powder"). A buy name would list the powder, in the
/// garlic's amount, and the garlic would never be bought.
private enum GarlicSwap {
    /// Closed on purpose: in "garlic or ginger" the second is another food, and either may be the one to buy.
    private static let swap: String = {
        let amounts = [
            #"[\d½¼¾⅓⅔⅛]\S*"#, #"\([^()]*\)"#, "one", "two", "half", "tspn", #"(?:tsp|tbsp|teaspoon|tablespoon|gram|pinch|dash)(?:es|s)?\.?"#,
            "g", "ml", "a", "an", "of", "about", "use", "equivalent", "level", "heaped", "heaping", "rounded", "scant", "small", "big", "jarred",
        ].joined(separator: "|")
        let kinds = #"garlic\s+(?:powder|granules|flakes|paste|pur[ée]e|salt)|(?:dried|granulated|powdered|minced|lazy)\s+garlic"#
        return #"or\s+(?:(?:\#(amounts))\s+)*(?:\#(kinds))\b"#
    }()
    /// What may go with the swap. Closed on purpose: any other word may be a food to buy ("or garlic paste and ginger").
    private static let note = #"(?:\s+(?:instead|to\s+taste|for\s+the\s+\w+|if\s+(?:needed|preferred|using|you\s+\w+))(?=\s*(?:[,;()\[\]]|$)))?"#
    /// The whole bracket, or the swap and a bracket of its own ("minced garlic (from a jar)"). Each gap is read from its start alone, so
    /// a damaged name with thousands of spaces doesn't stall a list.
    private static let pattern = #"(?<!\s)\s*[(\[]\s*"# + swap + note + #"\s*[)\]]"#
        + #"|(?<![\s,;/])[\s,;/]+(?:and\s?/\s?)?"# + swap + note + #"(?:\s*\([^()]*\))?"#

    /// `ingredient` without its swaps; as it is when no garlic comes before one ("onion powder or garlic powder"), or a dried one,
    /// whose "dried" the buy name drops.
    static func removed(from ingredient: Ingredient) -> Ingredient {
        let name = ingredient.writtenName
        // First, because every food comes through here and few name garlic.
        guard name.range(of: "garlic", options: .caseInsensitive) != nil,
              let first = name.range(of: pattern, options: [.regularExpression, .caseInsensitive]),
              case let before = IngredientWordMatcher.words(in: String(name[..<first.lowerBound])),
              before.contains("garlic"), !before.contains("dried") else { return ingredient }
        let bought = name.replacingOccurrences(of: pattern, with: "", options: [.regularExpression, .caseInsensitive])
        return ingredient.renamed(bought)
    }
}

/// Which amounts to buy cover a spoonful of the same food: 500 ml of olive oil covers a tablespoon. Closed on purpose,
/// because a food left off the list is worse than one listed twice: one word can be two products for herbs, spices and
/// anything sold by the piece (30 g of coriander, a teaspoon of ground coriander), so those list apart. Two exceptions: a
/// clove or head of garlic is always the fresh food a spoonful is chopped from, and a bunch of a `FreshHerb` covers a
/// spoonful the recipe says is the leaf.
enum SpoonfulCover {
    private static let measuredUnits: Set<String> = [
        "g", "kg", "oz", "lbs", "ml", "cl", "dl", "l", "cup", "fl oz", "pt", "qt", "gal",
        // Not a sachet: it holds a spoonful or two.
        "bag", "bottle", "box", "carton", "jar", "pack", "packet", "pot", "pouch", "tub",
    ]
    private static let aisles: Set<String> = [
        "Oils & Fats", "Sweeteners", "Baking Supplies", "Grains & Pasta", "Bakery", "Dairy & Eggs", "Sauces & Condiments",
        "Beverages",
    ]
    /// Words for a kind, wherever they stand; fresh and instant yeast are both just "yeast".
    private static let kindWords: Set<String> = ["dried", "fresh", "frozen", "canned", "ground", "powdered", "yeast"]

    /// Words a buy name may drop and still be the same food ("butter, melted", "extra virgin olive oil").
    private static let samePurchaseWords = Set([
        "extra", "virgin", "melted", "at", "room", "temperature", "cold", "chilled", "warm",
        "warmed", "lukewarm", "cubed", "diced", "chopped", "sliced", "cut", "into", "pieces", "small",
        "sifted", "divided", "optional", "heaped", "whisked", "beaten",
    ]).union(IngredientDescriptors.packing).union(IngredientDescriptors.degrees)

    private static let garlic = "garlic"
    static let garlicUnits = GarlicClove.headWords.union([GarlicClove.unit])
    /// What a recipe may say of ordinary garlic beside `samePurchaseWords`: its size, how it's cut, "(about 3 cloves)", "per bowl".
    private static let sameGarlicWords: Set<String> = samePurchaseWords.union([
        "fresh", "large", "medium", "whole", "peeled", "crushed", "minced", "pressed", "smashed", "grated", "halved",
        "thinly", "very", "and", "or", "about", "clove", "cloves", "per", "bowl", "unpeeled", "slivered", "mashed", "bashed", "in", "half",
        "of", "big", "fat", "skin", "on", "left", "g", "plump", "juicy", "organic", "good", "sized", "thickly", "coarsely", "freshly",
        "germ", "removed", "trimmed", "separated", "x",
    ]).union(GarlicClove.headWords)
    /// What may stand in the name itself.
    private static let garlicNameWords = sameGarlicWords.union([garlic]).subtracting(["in", "per", "bowl", "about"])

    /// Whether `ingredient` is plain garlic, however it's cut: not smoked, dried or pickled, nor a paste.
    static func isOrdinaryGarlic(_ ingredient: Ingredient) -> Bool {
        // A sign joins foods too ("garlic bulb & cloves", "garlic bulb; cloves"), and splitting into words would drop it.
        let name = ingredient.mainIngredientName
            .replacingOccurrences(of: #"[^\p{L}\p{N}\s,.'’()\[\]-]|\s-\s"#, with: " and ", options: .regularExpression)
        let words = IngredientWordMatcher.words(in: name)
        return words.filter { $0 == garlic }.count == 1 && garlicNameWords.isSuperset(of: words) && !joinsCloves(words)
            && !namesItsKind(ingredient.name, unit: ingredient.unit, listedAs: garlic)
    }

    /// Whether an "and" or "or" stands between garlic and its cloves or bulb: "garlic and cloves" is the spice too, "garlic cloves
    /// peeled and chopped" isn't.
    private static func joinsCloves(_ words: [String]) -> Bool {
        let parts = GarlicClove.cloveWords.union(GarlicClove.headWords).union([garlic])
        guard let first = words.firstIndex(where: parts.contains), let last = words.lastIndex(where: parts.contains) else { return false }
        return !Set(words[first...last]).isDisjoint(with: ["and", "or"])
    }

    /// Whether `written` says which kind to buy: a kind word, or more than how it's prepared or used is missing from
    /// the name it's `listedAs` ("sugar, brown" → "Sugar", "avocado oil mayonnaise" → "Avocado Oil").
    /// Of a `FreshHerb`, a bunch is the ordinary kind and a spoonful is too when it's the leaf.
    static func namesItsKind(_ written: String, unit: String, listedAs name: String) -> Bool {
        if FreshHerb.isHerb(name) {
            return !(FreshHerb.isBunchOrHandful(unit)
                ? FreshHerb.saysNoOtherKind(written, than: name) : FreshHerb.saysLeaf(written, of: name))
        }
        let isGarlic = IngredientNormalizer.strictFoodKey(name) == garlic
        // "garlic (or 1 tsp garlic powder)" is ordinary garlic: the bracket is what to use without it.
        let bought = isGarlic ? written.replacingOccurrences(of: #"\(\s*or\b[^)]*\)"#, with: "", options: [.regularExpression, .caseInsensitive])
            : written
        let kept = IngredientWordMatcher.words(in: IngredientNameFormatter.withoutUseNotes(bought).lowercased())
        let dropped = Set(kept).subtracting(IngredientWordMatcher.words(in: name.lowercased()))
        if isGarlic {
            return !dropped.allSatisfy { sameGarlicWords.contains($0) || $0.allSatisfy(\.isNumber) }
        }
        return !dropped.isSubset(of: samePurchaseWords) || saysKind(written)
    }

    private static func saysKind(_ name: String) -> Bool {
        !kindWords.isDisjoint(with: IngredientWordMatcher.words(in: name.lowercased()))
    }

    /// The foods (`strictFoodKey`) that `items` hold a covering amount of.
    static func foods(in items: [WeekShoppingSummary.Item]) -> Set<String> {
        Set(items.lazy.filter { !$0.isCupboardMeasure && !$0.namesItsKind }.compactMap { food(name: $0.name, unit: $0.unit) })
    }

    static func foods(in items: [ShoppingListModel]) -> Set<String> {
        Set(items.lazy.compactMap { food(name: $0.name, unit: $0.unit) })
    }

    private static func food(name: String, unit: String) -> String? {
        let unitKey = RecipeShoppingList.canonicalUnitKey(unit)
        if garlicUnits.contains(unitKey) {
            return IngredientNormalizer.strictFoodKey(name) == garlic ? garlic : nil
        }
        if unitKey == FreshHerb.bunch {
            return FreshHerb.isHerb(name) ? IngredientNormalizer.strictFoodKey(name) : nil
        }
        guard measuredUnits.contains(unitKey), !saysKind(name),
              aisles.contains(CategoryClassifier.categorize(name)) else { return nil }
        return IngredientNormalizer.strictFoodKey(name)
    }
}
