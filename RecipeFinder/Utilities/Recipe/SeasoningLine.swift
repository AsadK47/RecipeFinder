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
    /// `count` is how much the line says of a food ("salt, pepper, 2 bay leaves"), nil when it doesn't or says a spoonful; `unit` is what
    /// it counts in ("bunch", "g", "cup"), empty for pieces; `leads` when that stands before the food: "2 8-ounce onions" are 16 oz,
    /// "2 onions (1 pound)" are 2 onions.
    typealias Food = (name: String, count: Double?, unit: String, leads: Bool)

    private static let herbs = ["oregano", "basil", "thyme", "rosemary", "sage", "parsley", "dill", "tarragon", "marjoram", "mint"]
    /// Foods of their own beside the bare herb, as a line alone lists them: "Basil Leaves".
    private static let herbLeaves = (herbs + ["coriander"]).map { "\($0) leaves" }
    private static let spices = ["cumin", "cumin seeds", "cinnamon", "nutmeg", "cardamom", "allspice", "cloves"]
    private static let soldGround = ["paprika", "turmeric"]
    private static let jars = ["coriander seeds", "fennel seeds", "mustard seeds", "cayenne", "cayenne pepper", "garlic powder", "garlic granules",
                               "onion powder", "onion granules", "mustard powder", "chilli powder", "chili powder", "chilli flakes", "chili flakes",
                               "red pepper flakes", "garlic salt", "black garlic", "frozen garlic", "pickled garlic", "garam masala", "curry powder", "mixed herbs", "mixed spice", "italian seasoning", "msg"]
    /// Often the main amount of a line, so they keep a cup or a weight: "salt, 1/2 cup sugar".
    private static let staples = ["oil", "olive oil", "vegetable oil", "sunflower oil", "rapeseed oil", "canola oil", "sesame oil", "butter",
                                  "sugar", "brown sugar", "caster sugar", "golden caster sugar", "icing sugar", "demerara sugar", "muscovado sugar",
                                  "honey", "runny honey", "clear honey", "maple syrup", "golden syrup", "soy sauce", "lemon juice", "lime juice"]
    private static let foods: [(phrase: [String], kind: Kind)] = {
        let listed: [(Kind, [String])] = [
            (.herb, herbs + herbLeaves + ["bay leaf", "bay leaves"]),
            (.spice, spices + ["coriander", ginger]),
            (.soldGround, soldGround),
            (.other, ["salt", "pepper", "peppercorns", garlic] + jars + gingerRoots + staples + produce),
        ]
        // Longest first, so "garlic salt" isn't salt.
        return listed.flatMap { kind, names in names.map { (IngredientWordMatcher.words(in: $0), kind) } }
            .sorted { $0.0.count > $1.0.count }
    }()
    /// Which of the food it is or how it's cut; kept, for the buy name to read as it does in a line alone.
    private static let describingWords = Set([
        dried, ground, "fresh", "chopped", "crushed", "smoked", "sweet", "hot", "mild", "extra", "virgin",
        "light", "dark", "soft", "granulated", "white", "unsalted", "salted", "melted", "toasted",
        "minced", "peeled", "sliced", "grated",
    ]).union(IngredientDescriptors.degrees)
    private static let garlic = "garlic"
    /// Not seasonings, but often in a line of them: "lemon, salt and pepper". "White onion" is a word and an onion.
    private static let onionKinds = ["red", "brown", "yellow", "spring", "green"]
    private static let onions = ([""] + onionKinds.map { "\($0) " }).flatMap { ["\($0)onion", "\($0)onions"] }
    private static let onionWords: Set<String> = ["onion", "onions"]
    private static let produce = onions + ["lemon", "lemons", "lime", "limes"]
    /// Bought by the piece, so a number beside them is how many. Any other counted food may be the vegetable: "salt, paprika, 1 pepper".
    private static let counted = Set(([garlic, ginger, "bay leaf", "bay leaves"] + gingerRoots + produce).map { IngredientWordMatcher.words(in: $0) })
    /// What each food is bought in besides pieces and spoonfuls, by canonical token: "grams" and "pound" count too.
    private static let units: [[String]: Set<String>] = {
        let listed = [(produce, produceUnits), ([ginger] + gingerRoots, gingerUnits), ([garlic], weights.union(["inch"])),
                      (spices + soldGround + jars, weights), (staples + herbs + herbLeaves + ["coriander"], measuredUnits)]
        return Dictionary(listed.flatMap { names, units in names.map { (IngredientWordMatcher.words(in: $0), units) } }, uniquingKeysWith: { first, _ in first })
    }()
    private static let weights: Set<String> = ["g", "kg", "oz", "lbs"]
    private static let produceUnits = weights.union(["bunch"])
    static let gingerUnits = weights.union(["inch", "piece", "slice"])
    private static let measuredUnits = produceUnits.union(["cup", "ml", "cl", "dl", "l", "pt", "qt", "gal", "stick", "handful", "sprig"])
    /// One when no number says how many: "large bunch spring onions".
    private static let unitsOfOne: Set<String> = ["bunch", "handful"]
    private static let weightWords = #"(?:g|gr|grams?|grammes?|kg|kilos?|kilograms?|oz|ounces?|lbs?|pounds?)"#
    private static let spoonWords = #"(?:tbsps?|tablespoons?|tsps?|teaspoons?)"#
    private static let volumeWords = #"(?:cups?|ml|millilit(?:er|re)s?|cl|dl|l|lit(?:er|re)s?|pints?|quarts?|gallons?)"#
    /// Stands for the point of "1.3kg", which the split into words would drop; a letter, so it stays.
    private static let decimalMark: Character = "ː"
    private static let sizes: Set<String> = ["small", "medium", "large", "extra", "unwaxed", "organic"]
    /// "Garlic and onion powder" is two powders; with a comma ("garlic, onion powder") or a cut ("minced garlic and onion powder") the garlic is fresh.
    private static let sharedPowder =
        #"(?<!\b(?:fresh|minced|crushed|chopped|sliced|grated|peeled) )\b(garlic|onion|chill?i)\s*(?:\band\b|[&+])\s*(?!\1)(garlic|onion|chill?i) (powder|granules|salt)\b"#
    private static let sharedJuice = #"\b(lemon|lime)\s*(?:\band\b|[&+])\s*(?!\1)(lemon|lime) (juice)\b"#
    /// The juice or zest of a number of lemons is that many to buy; with no number ("juice of lemon") it may be bottled.
    /// How much juice they give says nothing of how many: "2 tbsp juice of 2 lemons".
    private static let fruitForJuice =
        #"(?:(?<![\w.,/\#(decimalMark)\#(NumberText.fractionGlyphString)])[\d\#(NumberText.fractionGlyphString)][\d\#(NumberText.fractionGlyphString)\#(decimalMark)]* ?(?:\#(spoonWords)|\#(volumeWords)) (?:of )?)?"#
        + #"\b(?:(?:the|fresh|freshly|finely|grated|squeezed) )*(?:juice|zest)(?: ?(?:and|&|\+) ?(?:(?:finely|grated|freshly|squeezed) )*(?:juice|zest))? (?:of|from) (?=(?:an?|\d*[\#(NumberText.fractionGlyphString)]?) (?:\w+ ){0,2}(?:lemons?|limes?)\b)"#
    /// Left where a juice stood, so a fruit to juice is told from a fruit beside it; the split into words drops it.
    private static let juiceMark: Character = "•"
    /// How much a food gives, which says nothing of what to buy: "juice of 1 lemon (about 3 tbsp)". The import may leave its "about" alone.
    /// Not after a pepper, cut or not: the measure tells the seasoning from the vegetable.
    private static let measure = #"[\d\#(NumberText.fractionGlyphString)][^\s(),]*?\s*(?:tbsp|tablespoons?|tsp|teaspoons?|ml|cups?)\b\.?"#
    private static let measureNote =
        #"(?<!\bpepper\b[^;&+]{0,40})[,(]\s*(?:\#(NumberText.about)|\#(measure))\)?\s*(?=[,;&+]|\b(?:and|plus)\b|$)"#
    /// "Salt, about 1 tsp paprika": how sure the amount is says nothing of the food.
    private static let aboutAmount = NumberText.about + #"\s*(?=\.?\d|[\#(NumberText.fractionGlyphString)])"#
    /// "1 tsp/5 ml" and "200g / 7oz": one amount in two measures, told from a slash between foods by the units on both sides.
    private static let doubledMeasure: String = {
        let measure = #"[\d\#(NumberText.fractionGlyphString)][\d\#(NumberText.fractionGlyphString)\#(decimalMark).,–-]*\s*(?:tbsp|tablespoons?|tsp|teaspoons?|ml|cups?|fl oz|\#(weightWords))\b\.?"#
        return "(" + measure + #")\s*/\s*"# + measure + #"(?:\s+\d+\s*(?:oz|ounces?)\b\.?)?"#
    }()
    private static let size = #"(?:small|medium|large|big)"#, piece = #"(?:pieces?|knobs?|thumbs?|chunks?)"#
    /// Ginger measured as only the root is, with "fresh" said for it, so it isn't taken for the jar. The size of a piece isn't how many
    /// ("2cm piece ginger" is 1), as `PieceSize` reads it on a line of its own.
    private static let rootMeasures: [(pattern: String, fresh: String)] = {
        let number = #"(?:[\d\#(NumberText.fractionGlyphString)][\d\#(NumberText.fractionGlyphString)\#(decimalMark).]*|an?\b)"#
        let root = #"\s+(?:of\s+)?(?:fresh\s+)?(?=(?:(?:\#(cutsOfFresh))\s+)?(?:root\s+)?ginger\b(?!\#(SoldDried.jarAside)))"#
        let start = #"(?<![\w.\#(NumberText.fractionGlyphString)])"#
        // "1 inch piece" is an inch, as the import reads it, and "1-inch piece" one piece.
        let length = number + #"(?:[\s-]*(?:[cm]m|in|["”″])|-\s*inch(?:es)?)"#
        return [
            (start + #"(?:(?:1|an?)\s+)?(?:\#(size)\s+)?\#(length)(?:\s*/\s*\#(length))?[\s-]*\#(piece)\#(root)"#, "1 fresh "),
            (start + #"\#(number)\s*(?:[cm]m|["”″])\#(root)"#, "1 fresh "),
            (start + #"(?:\#(size)\s+)?(?:thumb|knob|chunk)(?:s|[\s-]*sized?)?(?:\s+\#(piece))?\#(root)"#, "fresh "),
            (start + #"\#(size)\s+\#(piece)\#(root)"#, "fresh "),
            (start + #"(\#(number)\s*(?:inch(?:es)?|\#(weightWords)))\s+\#(piece)\#(root)"#, "$1 fresh "),
            (start + #"(\#(number)[\s-]*(?:inch(?:es)?|pieces?|slices?|\#(weightWords)))\#(root)"#, "$1 fresh "),
        ]
    }()
    /// Ginger with nothing before it but how it's cut, then a measure only the root has: "ginger 15g", "ginger, 2cm piece" and "ginger (1 inch)".
    /// The measure must end its clause, or it's the next food's: "ginger, 15g garlic".
    private static let gingerThenMeasure: (inBrackets: String, inClause: String, beforeKind: String, afterKind: String) = {
        let number = #"(?:\d[\d\#(NumberText.fractionGlyphString)\#(decimalMark)./ –-]*+|[\#(NumberText.fractionGlyphString)]|an?\b)"#
        let unit = #"(?:[cm]m|in(?:ch(?:es)?)?|["”″]|slices?|\#(weightWords))"#
        let measure = #"(\#(number)[\s-]*\#(unit)(?:[\s-]*\#(piece))?|(?:(?:1|an?)\s+)?(?:\#(size)\s+)?\#(piece)(?:[\s-]*sized?)?(?:\s+\#(piece))?)"#
        let joiner = #"[,;&+]\s*|\b(?:and|plus)\s+"#
        let root = #"((?:(?:fresh|\#(cutsOfFresh))\s+){0,2}(?:root\s+ginger|ginger(?:\s+root)?))"#
        let ginger = #"(^\s*|\#(joiner))"# + root
        // Not at the start: "ginger 15g (paste), 2 cloves garlic" would list the paste alone.
        let laterGinger = "(\(joiner))" + root
        let end = #"(?=\s*(?:$|[,;&+]|(?:and|plus)\b))"#
        let kind = #"\(([^)]*\b(?:dried|dry|ground|powder(?:ed)?|paste|stem|crystalli[sz]ed|candied|pickled|frozen|jar)\b[^)]*)\)"#
        // "(a 2cm piece, peeled)" and "(15 to 20g)" say no more of what to buy than "(2cm piece)" and "(20g)".
        let inBrackets = #"\s*+\(\s*+\#(cutsOpeningBracket)(?:\#(NumberText.about)\s*+)?(?:an?\s+(?=\d))?\#(lowerInBracket)"# + measure + secondMeasureInBracket + cutsInBracket + #"\s*+\)"#
        return (ginger + inBrackets,
                ginger + #"\s*+(?:[,:–—-]\s*+)?"# + measure + end,
                laterGinger + #"\s*+(?:[,:–—-]\s*+)?\(?"# + measure + #"\)?\s*+"# + kind,
                laterGinger + #"\s*+"# + kind + #"\s*+(?:[,:–—-]\s*+)?\(?"# + measure + #"\)?"# + end)
    }()
    /// Garlic with nothing before it but how it's cut, then how much of it: "garlic, 2 cloves", "garlic 10g" and "garlic (2 cloves, crushed)".
    /// A bracket may give a spoonful or a bare number too, which is cloves: "garlic (1 tbsp minced)" and "garlic (2)".
    private static let garlicThenMeasure: (inBrackets: String, inClause: String, oneInBrackets: String, countInBrackets: String) = {
        let number = #"(?:\d[\d\#(NumberText.fractionGlyphString)\#(decimalMark)./ –-]*+|[\#(NumberText.fractionGlyphString)]|(?:an?|\#(countingWords.joined(separator: "|")))\b)"#
        func measure(_ units: String) -> String {
            #"(\#(number)\s*(?:(?:small|medium|large|\#(cloveSizes.sorted().joined(separator: "|")))\s+)?(?:cloves?|heads?|bulbs?|\#(units)))\b"#
        }
        let named = #"(^\s*|[,;&+]\s*|\b(?:and|plus)\s+)((?:(?:fresh|\#(cutsOfFresh))\s+){0,2}garlic)"#
        // A cut may be the next food's: "garlic, 10g chopped parsley".
        let end = #"(?="# + cutsInBracket + #"\s*(?:$|[,;&+]|(?:and|plus)\b))"#
        // "Salt, garlic, 2 cloves, pepper" may mean the spice: between commas they're the garlic's when a cut, an amount or nothing follows.
        // Nobody says how big the spice is: "garlic, 2 fat cloves, butter 50g".
        let spice = #"(?![,;][^,;]*(?<!\b(?:small|medium|large|\#(cloveSizes.sorted().joined(separator: "|")))\s)\bcloves?\s*[,;&+]\s*(?!\s|$|[\d\#(NumberText.fractionGlyphString)]|(?:\#(noteWords.sorted().joined(separator: "|")))\b))"#
        let opening = named + #"\s*+\(\s*+\#(cutsOpeningBracket)(?:\#(NumberText.about)\s*+)?"#
        let closing = cutsInBracket + #"\s*+\)"# + end
        return (opening + measureBeforeCloves + lowerInBracket + measure(weightWords + "|" + spoonWords) + secondMeasureInBracket + closing,
                named + #"\s*+"# + spice + #"(?:[,:–—-]\s*+)?"# + measure(weightWords) + end,
                opening + "(1)" + closing,
                opening + lowerInBracket + #"(1?\d(?:\s?[–-]\s?1?\d)?)"# + closing)
    }()
    /// The "15 to " of "(15 to 20g)".
    private static let lowerInBracket = #"(?:\d[\d.\#(NumberText.fractionGlyphString)]*+\s*+(?:to|or)\s+(?=\d))?"#
    private static let cutInBracket = #"(?:finely|roughly|thinly|coarsely|freshly|\#(cutsOfFresh))\b"#
    /// How the food is cut, after its measure: ", peeled and finely grated". An "and" or "or" before anything but a cut brings another food.
    private static let cutsInBracket = #"(?:[\s,;]++(?:(?:and|or|&)\s++)?\#(cutInBracket))*+"#
    /// The "peeled and crushed, " of "(peeled and crushed, 2 cloves)".
    private static let cutsOpeningBracket = #"(?:\#(cutInBracket)\#(cutsInBracket)[\s,;]++)?"#
    /// The ", 10g" of "(2 cloves, 10g)": the same amount said again, so the first is enough.
    private static let secondMeasureInBracket = "(?:" + orInBracket + amountInBracket + #"(?:cloves?|\#(weightWords))\b)?"#
    /// The "10g, " of "(10g, 4 cloves)": the cloves are how many to buy, whatever they weigh.
    private static let measureBeforeCloves = "(?:" + amountInBracket + #"(?:cloves?|\#(weightWords)|\#(spoonWords))\b"# + orInBracket
        + "(?=" + amountInBracket + #"(?:(?:small|medium|large|\#(cloveSizes.sorted().joined(separator: "|")))\s+)?cloves?\b))?"#
    private static let orInBracket = #"\s*+(?:[,;/]\s*+(?:or\b)?|\bor\b)\s*+(?:\#(NumberText.about)\s*+)?"#
    private static let amountInBracket = lowerInBracket + #"\d[\d\#(NumberText.fractionGlyphString)\#(decimalMark)./ –-]*+"#
    /// Beside these, "cloves" may be the spice: "1 cinnamon stick, garlic, 2 cloves, 3 cardamom pods".
    private static let wholeSpices = ["cinnamon", "cardamom", "star anise", "allspice", "nutmeg", "mace", "peppercorn"]
    private static let dryGarlicWords: Set<String> = ["powder", "granules", "salt"]
    private static let cloveWords: Set<String> = ["clove", "cloves", "of"]
    /// Said of a clove, "2 fat cloves"; of any other food these may name another one.
    private static let cloveSizes: Set<String> = ["fat", "plump", "big"]
    private static let countingWords = ["one", "two", "three", "four", "five", "six", "seven", "eight", "nine", "ten"]
    private static let dried = "dried", ground = "ground"
    /// A note between commas on the food before it ("black pepper, freshly ground"). Not "dried" or "ground" alone: they say which to buy.
    private static let noteWords = Set(["freshly", "cracked", "milled", "crushed", "coarsely", "finely", "roughly", "chopped", "melted",
                                                 "thinly", "sliced", "diced", "peeled", "halved", "quartered", "minced", "grated", "juiced",
                                                 "squeezed", "strained"]).union(IngredientDescriptors.packing)
    /// Cuts of the vegetable, not of peppercorns: "pepper, sliced".
    private static let vegetableCuts: Set<String> = ["sliced", "diced", "halved", "quartered", "peeled", "minced", "softened"]
    /// Cuts of a fresh herb or root, not of the jar.
    private static let freshCuts: Set<String> = ["chopped", "grated", "minced", "sliced", "crushed", "peeled"]
    /// For a pattern: "chopped|crushed|…".
    static let cutsOfFresh = freshCuts.sorted().joined(separator: "|")
    /// The cuts nobody makes to what's in a jar. "Crushed" may be said of dried rosemary.
    private static let neverDriedCuts = freshCuts.subtracting(["crushed"])
    private static let ginger = "ginger"
    /// By their own name, always the root.
    private static let gingerRoots = ["root ginger", "ginger root"]
    private static let joiners: Set<String> = ["and", "plus"]

    private static func listedName(_ food: String) -> String? {
        RecipeShoppingList.item(from: Ingredient(baseQuantity: 0, unit: "", name: food))?.name
    }

    /// Each food by its own words ("light soy sauce"): three or more, two with a comma between them, or the one fruit of a juice
    /// ("juice of 1 lemon"); nil for any other line.
    /// `hasAmount` when the recipe gives the line an amount of its own. `splittingMeasured` to take two foods joined by "and" apart too, when
    /// the second has an amount of its own: "1 tsp cumin and 1 tsp paprika", "salt and 1 tsp paprika".
    static func seasonings(in written: String, hasAmount: Bool = false, splittingMeasured: Bool = false) -> [Food]? {
        // First, because every food comes through here and few name several.
        let lowercased = written.lowercased()
        let opensWithJuice = opensWithJuice(lowercased)
        guard opensWithJuice || lowercased.contains(where: ",;&+".contains) || joiners.contains(where: { lowercased.contains(" \($0) ") }) else { return nil }
        // A comma between the foods splits them without this, and the rest of the reading is slow.
        guard !splittingMeasured || !hasCommaBetween(in: lowercased) else { return nil }
        let unnoted = withMeasuredRootAsFresh(sayingMeasureBeforeGarlic(withAmountsAsOneWord(IngredientLineParser.withoutHeapWords(SaltAndPepper.withoutUse(withCutsBesideFood(lowercased, hasAmount: hasAmount))))
            .replacingOccurrences(of: aboutAmount, with: "", options: .regularExpression)
            .replacingOccurrences(of: doubledMeasure, with: "$1", options: .regularExpression), isShared: sharesAmount(lowercased)), isShared: sharesAmount(lowercased) || (!hasAmount && endsInGroundGinger(lowercased)))
            .replacingOccurrences(of: sharedPowder, with: "$1 $3 and $2 $3", options: .regularExpression)
            .replacingOccurrences(of: sharedJuice, with: "$1 $3 and $2 $3", options: .regularExpression)
            .replacingOccurrences(of: fruitForJuice, with: " \(juiceMark) ", options: .regularExpression)
            .replacingOccurrences(of: measureNote, with: "", options: .regularExpression)
        let line = unnoted.replacingOccurrences(of: "[,;&+]", with: " and ", options: .regularExpression)
        // A slash is "or" as often as "and".
        guard line.range(of: #"[a-z)]\s*/"#, options: .regularExpression) == nil else { return nil }
        let parts = withBothOnions(withBothPeppers(IngredientWordMatcher.words(in: line).split { joiners.contains($0) }.map { Array($0) }), hasAmount: hasAmount)
        guard parts.count > 1 || opensWithJuice else { return nil }
        // "Garlic, cloves" is the garlic, not the spice.
        guard !parts.contains(where: { $0.contains(garlic) && dryGarlicWords.isDisjoint(with: $0) }) || !parts.contains(where: isBareCloves) else { return nil }
        // The cut alone, or it's the next food's: "pepper, sliced lemon".
        guard !zip(parts, parts.dropFirst()).contains(where: { $0 == ["pepper"] && noteWords.isSuperset(of: $1) && !vegetableCuts.isDisjoint(with: $1) }) else { return nil }
        // "Onion, pepper and garlic": without salt, the pepper may be the vegetable.
        guard !parts.contains(["pepper"]) || parts.contains(where: { $0.contains("salt") && !$0.contains(garlic) })
                || !parts.contains(where: { !onionWords.isDisjoint(with: $0) && dryGarlicWords.isDisjoint(with: $0) }) else { return nil }

        var places: [String: Int] = [:], seasonings: [Food] = []
        var lead: Lead?
        for part in parts where !noteWords.isSuperset(of: part) && part != ["freshly", ground] {
            // "1 tsp dried oregano, 2 tbsp chopped parsley". Joined by "and", its own amount is enough: "1 tsp dried oregano and 1 tbsp basil".
            let isCutFresh = !neverDriedCuts.isDisjoint(with: part) || (part.contains(ginger) && part.contains { ["crushed", "fresh"].contains($0) })
            // The herbs after a fresh one may be fresh too: "1 tsp dried thyme, 2 tbsp chopped parsley and basil".
            if isCutFresh, lead?.kind == .herb { lead = nil }
            let isFresh = isCutFresh || (splittingMeasured && (lead?.kind == .herb || !freshCuts.isDisjoint(with: part)))
            guard !(splittingMeasured && isPepperByWeight(part)), let food = food(in: part, after: isFresh ? nil : lead), let name = listedName(food.written) else { return nil }
            lead = food.lead ?? lead
            let key = IngredientNormalizer.sameFoodKey(name)
            guard let place = places[key] else {
                places[key] = seasonings.count
                seasonings.append((food.written, food.count, food.unit, food.leads))
                continue
            }
            // "Salt, 1 tsp sugar, 100g sugar" is 100 g to buy.
            if seasonings[place].count == nil, food.count != nil { (seasonings[place].count, seasonings[place].unit, seasonings[place].leads) = (food.count, food.unit, false) }
            // The zest of one lemon and the juice of two come from two.
            if let first = seasonings[place].count, let count = food.count, seasonings[place].unit == food.unit { seasonings[place].count = max(first, count) }
        }
        if seasonings.count == 1 {
            // Without a number, or beside a fruit that isn't juiced ("plus 1 lime, quartered"), the line as written says more.
            let fruits = parts.filter { !noteWords.isSuperset(of: $0) }.count
            guard opensWithJuice, seasonings[0].count != nil, !seasonings[0].name.contains(dried),
                  unnoted.filter({ $0 == juiceMark }).count == fruits else { return nil }
            return seasonings
        }
        // Prep words alone name no food: the line lists as written, not as nothing.
        guard seasonings.count == 2 else { return seasonings.count > 2 ? seasonings : nil }
        let names = seasonings.map(\.name)
        guard !saysSameFood(names) else { return nil }
        if hasCommaBetween(in: unnoted) { return seasonings }
        // "Juice of 1 lemon and 1 lime" may be the juice of both, or of one beside the other.
        let measured = parts.filter { !noteWords.isSuperset(of: $0) }
        // Two parts, or a food measured twice would lose an amount: "1 tbsp butter and 1 onion and 100g butter".
        return splittingMeasured && !opensWithJuice && measured.count == 2 && opensWithAmount(measured[1]) ? seasonings : nil
    }

    /// The foods the list takes `written` apart into when the recipe gives the line no amount, joined by a comma or by "and".
    static func foodsApart(in written: String) -> [Food]? {
        seasonings(in: written) ?? seasonings(in: written, splittingMeasured: true)
    }

    /// "salt, garlic, " before an amount.
    private static let laterRootAtEnd = #"(?:[,;&+]|\b(?:and|plus)\b)[^,;&+]*\b(?:garlic|ginger(?:\s+root)?)\s*[,:–—-]?\s*$"#

    /// Whether the amount between `opening` and `following` in `written` is a later food's, not the line's: "salt, 1.3kg onions",
    /// "salt, 1 tsp paprika". Not when no food comes after it ("butter, 60g melted, salt"), nor in a line that isn't split.
    static func measuresLaterFood(in written: String, after opening: String, before following: String) -> Bool {
        guard opening.contains(where: ",;&+".contains) || !joiners.isDisjoint(with: IngredientWordMatcher.words(in: opening)),
              let foods = foodsApart(in: written) else { return false }
        // An amount alone in its clause measures the food before it: "butter, 2 cups, 100g sugar".
        let isAlone = opening.last { !$0.isWhitespace }.map(",;".contains) == true
            && following.range(of: #"^[\s.]*(?:[,;&+–—-]|(?:and|plus)\b)"#, options: [.regularExpression, .caseInsensitive]) != nil
        // With another food before that one, it isn't the line's: "salt, garlic, 2 cloves".
        if foods.dropFirst().contains(where: { $0.count != nil }), opening.range(of: laterRootAtEnd, options: [.regularExpression, .caseInsensitive]) != nil { return true }
        if !isAlone, foods.dropFirst().contains(where: { $0.count != nil && !$0.unit.isEmpty }) { return true }
        // Past the start of a range ("salt, 1 to"), nothing may stand between the joiner and the amount.
        let clause = opening.split(omittingEmptySubsequences: false) { ",;&+".contains($0) }.last ?? ""
        let last = IngredientWordMatcher.words(in: String(clause)).last { !["to", "or"].contains($0) && $0.first?.isNumber != true }
        return (last.map(joiners.contains) ?? true) && namesFood(following, besides: foods[0].name)
    }

    /// Whether the words before the next joiner are a food other than `first` ("garlic, 3 cloves garlic, salt"), not a use ("to serve") or
    /// a note on the one before: every part of a line that's split is one of these.
    private static func namesFood(_ following: String, besides first: String) -> Bool {
        let clause = SaltAndPepper.withoutUse(following.lowercased().prefix { !",;&+".contains($0) }.description)
        let words = Array(IngredientWordMatcher.words(in: clause).prefix { !joiners.contains($0) })
        guard !noteWords.isSuperset(of: words) else { return false }
        let keys = [food(in: words, after: nil)?.written, first].map { $0.flatMap(listedName).map(IngredientNormalizer.sameFoodKey) }
        return keys[0] != keys[1]
    }

    /// Whether `written` starts with the juice or zest of a fruit, so an amount before it ("60 ml juice of 2 lemons") isn't the fruit's.
    static func opensWithJuice(_ written: String) -> Bool {
        // The search is slow, and every food comes through here.
        guard ["juice", "zest"].contains(where: { written.lowercased().contains($0) }) else { return false }
        return written.range(of: #"^\s*(?:(?:the|fresh|freshly|finely|grated|squeezed) )*(?:juice|zest)\b"#, options: [.regularExpression, .caseInsensitive]) != nil
    }

    /// Whether one of `two` foods holds all the other's words, so it says which to buy: "oil, vegetable oil".
    private static func saysSameFood(_ two: [String]) -> Bool {
        let words = two.map { Set(IngredientWordMatcher.words(in: $0.lowercased())) }
        return words[0].isSubset(of: words[1]) || words[1].isSubset(of: words[0])
    }

    /// Whether a comma stands between two foods. Joined by "and" alone they may be the flavours of one, and a buy name keeps both.
    private static func hasCommaBetween(in line: String) -> Bool {
        let opening = line.prefix { !",;".contains($0) }
        return !opening.contains(where: "&+".contains) && joiners.isDisjoint(with: IngredientWordMatcher.words(in: String(opening)))
    }

    /// "200g pepper" and "1 cup pepper" are the vegetable, unlike "1 tsp pepper", "20g black pepper" and "5g cayenne pepper".
    private static func isPepperByWeight(_ part: [String]) -> Bool {
        part.contains("pepper") && part.contains(where: isAmount) && Set(["black", "cayenne", "flakes"]).isDisjoint(with: part)
            && part.contains { word in measuredUnits.contains(RecipeShoppingList.canonicalUnitKey(String(word.drop { !$0.isLetter }))) }
    }

    /// "1 tsp paprika", not the "paprika" of "1 tsp cumin and paprika", which may share the cumin's spoonful.
    private static func opensWithAmount(_ part: [String]) -> Bool {
        part.first.map { number($0) != nil || $0.first?.isNumber == true } == true
    }

    /// `parts` with "pepper" after a kind that leaves it to the next: "black and white pepper".
    private static func withBothPeppers(_ parts: [[String]]) -> [[String]] {
        zip(parts, parts.dropFirst() + [[]]).map { part, next in
            guard SaltAndPepper.isKindAlone(part), let pepper = next.last, SaltAndPepper.isKindAlone(next.dropLast()), ["pepper", "peppercorns"].contains(pepper) else { return part }
            return part + [pepper]
        }
    }

    /// `line` with the cut that follows a measured herb or ginger said beside it: "2 tbsp parsley, chopped", whose last clause is dropped as a
    /// note. Without an amount the cut may be of every food before it: "dried basil, oregano and thyme, chopped".
    private static func withCutsBesideFood(_ line: String, hasAmount: Bool) -> String {
        guard neverDriedCuts.contains(where: line.contains) else { return line }
        var clauses = line.components(separatedBy: ",")
        for index in clauses.indices.dropLast() {
            let note = IngredientWordMatcher.words(in: clauses[index + 1])
            guard !neverDriedCuts.isDisjoint(with: note), noteWords.union(joiners).isSuperset(of: note) else { continue }
            let foods = clauses[index].split { ";&+".contains($0) }.flatMap { IngredientWordMatcher.words(in: String($0)).split { joiners.contains($0) } }
            // What says already which it is needs no cut to tell: "2 tsp dried mint, chopped". Fresh ginger does, or it isn't read at all.
            guard let food = foods.last, let name = food.last, name == ginger || name == "coriander" || herbs.contains(name),
                  freshCuts.union([dried, ground] + (name == ginger ? [] : ["fresh"])).isDisjoint(with: food),
                  let cut = note.first(where: neverDriedCuts.contains),
                  (index == 0 && foods.count == 1 && hasAmount) || food.contains(where: saysAmount) else { continue }
            clauses[index] += " " + cut
        }
        return clauses.joined(separator: ",")
    }

    /// `line` with "1 fresh ginger" for "2cm piece of ginger" and "15g fresh ginger" for "15g ginger". `isShared` when "each" gives the amount to every food, which
    /// `withoutUse` has taken out of `line` by then.
    private static func withMeasuredRootAsFresh(_ line: String, isShared: Bool) -> String {
        guard line.contains(ginger) else { return line }
        let measuredFirst = isShared ? line : sayingMeasureBeforeGinger(line)
            .replacingOccurrences(of: gingerThenMeasure.inClause, with: "$1$3 $2", options: .regularExpression)
        return rootMeasures.reduce(measuredFirst) { $0.replacingOccurrences(of: $1.pattern, with: $1.fresh, options: .regularExpression) }
    }

    /// "15g ginger" for "ginger (15g)", so a line of several foods can lose its brackets and still say how much ginger to buy.
    static func sayingMeasureBeforeGinger(_ line: String) -> String {
        guard line.contains("("), line.localizedCaseInsensitiveContains(ginger), !sharesAmount(line) else { return line }
        // A few grams beside a ground spice are what the spoonful weighs: "1 tsp ground cinnamon, nutmeg and ginger (5g)".
        let isJar = line.range(of: #"\bground\b.*\bginger\s*+\(\s*+(?:\d\s*+(?:to|or|[–-])\s*+)?[\d\#(NumberText.fractionGlyphString)](?:\.\d+)?\s*+g(?:rams?)?\b\#(secondMeasureInBracket)\s*+\)"#, options: [.regularExpression, .caseInsensitive]) != nil
        guard !isJar else { return line }
        return line.replacingOccurrences(of: gingerThenMeasure.inBrackets, with: "$1$3 $2", options: [.regularExpression, .caseInsensitive])
    }

    /// "2 cloves garlic" for "garlic, 2 cloves" and "garlic (2 cloves)". `isShared` as in `withMeasuredRootAsFresh`.
    static func sayingMeasureBeforeGarlic(_ line: String, isShared: Bool = false) -> String {
        guard line.localizedCaseInsensitiveContains(garlic), !isShared, !sharesAmount(line) else { return line }
        let mayBeSpice = line.localizedCaseInsensitiveContains("clove") && namesWholeSpice(line)
        let options: String.CompareOptions = [.regularExpression, .caseInsensitive]
        let counted = !line.contains("(") ? line : line.replacingOccurrences(of: garlicThenMeasure.oneInBrackets, with: "$1$3 clove $2", options: options)
            .replacingOccurrences(of: garlicThenMeasure.countInBrackets, with: "$1$3 cloves $2", options: options)
        return (mayBeSpice ? [garlicThenMeasure.inBrackets] : [garlicThenMeasure.inBrackets, garlicThenMeasure.inClause]).reduce(counted) {
            $0.replacingOccurrences(of: $1, with: "$1$3 $2", options: options)
        }
    }

    /// Beside one, "cloves" may be the spice.
    static func namesWholeSpice(_ line: String) -> Bool { wholeSpices.contains(where: line.localizedCaseInsensitiveContains) }

    /// Whether a part of a line is one food of the closed list: "1 tsp salt", "garlic", "2 onions".
    static func isSeasoning(_ part: String) -> Bool {
        food(in: IngredientWordMatcher.words(in: withAmountsAsOneWord(part.lowercased())), after: nil) != nil
    }

    /// "15g ginger ground" for "ginger 15g (ground)", so the line can lose its brackets and not list the root.
    static func sayingKindOfMeasuredGinger(_ line: String) -> String {
        guard line.contains("("), line.localizedCaseInsensitiveContains(ginger) else { return line }
        return line
            .replacingOccurrences(of: gingerThenMeasure.beforeKind, with: "$1$3 $2 $4", options: [.regularExpression, .caseInsensitive])
            .replacingOccurrences(of: gingerThenMeasure.afterKind, with: "$1$4 $2 $3", options: [.regularExpression, .caseInsensitive])
    }

    /// "Ground cumin, coriander and ginger 5g", with no other amount: a few grams of the jar, as the spices before it are.
    private static func endsInGroundGinger(_ line: String) -> Bool {
        line.range(of: #"^\D*\bground\b\D*\bginger\s*+(?:[,:–—-]\s*+)?\d(?:\#(decimalMark)\d+)?\s*+g(?:rams?)?\b"#, options: .regularExpression) != nil
    }

    /// "Garlic, ginger, 15g each": the amount isn't the ginger's alone.
    private static func sharesAmount(_ line: String) -> Bool {
        line.range(of: #"\beach\b"#, options: [.regularExpression, .caseInsensitive]) != nil
    }

    /// "2", "½", "a" or "two".
    private static func saysAmount(_ word: String) -> Bool {
        number(word) != nil || word.first?.isNumber == true || word == "half" || countingWords.contains(word)
    }

    /// `parts` with "onion" after a kind that leaves it to the next: "1 red and 1 white onion". Not when the two share an amount
    /// ("1 kg red and white onions"): how much of each isn't said.
    private static func withBothOnions(_ parts: [[String]], hasAmount: Bool) -> [[String]] {
        func kind(_ part: [String]) -> [String] {
            let isMeasured = part.contains(where: isAmount)
            return part.filter { !sizes.contains($0) && !isAmount($0) && !(isMeasured && ($0 == "of" || produceUnit($0) != nil)) }
        }
        return zip(parts, parts.dropFirst() + [[]]).enumerated().map { index, pair in
            let (part, next) = pair
            let hasOwnAmount = part.contains(where: isAmount) || (index == 0 && hasAmount)
            guard !hasOwnAmount || next.contains(where: isAmount) else { return part }
            let own = kind(part), nexts = kind(next)
            guard own.count == 1, nexts.count == 2, onionWords.contains(nexts[1]),
                  [own[0], nexts[0]].allSatisfy({ $0 == "white" || onionKinds.contains($0) }) else { return part }
            return part + ["onion"]
        }
    }

    /// How much `words` say of a food: "2", or "200g", "200 g" and "a bunch of" when it's bought in those `units`; nil for anything else.
    private static func amount(_ words: [String], in units: Set<String>) -> (count: Double, unit: String)? {
        if words.count == 1, let count = number(words[0]) { return (count, "") }
        var said = words.filter { $0 != "of" }
        // "200g" is a number and its unit.
        if said.count == 1, let start = said[0].firstIndex(where: { $0.isLetter && $0 != decimalMark }), start != said[0].startIndex {
            said = [String(said[0][..<start]), String(said[0][start...])]
        }
        guard let unit = said.last.map(RecipeShoppingList.canonicalUnitKey), units.contains(unit) else { return nil }
        if said.count == 1 { return unitsOfOne.contains(unit) ? (1, unit) : nil }
        return said.count == 2 ? number(said[0]).map { ($0, unit) } : nil
    }

    /// "2", "a" or "200g".
    private static func isAmount(_ word: String) -> Bool {
        number(word) != nil || (word.first?.isNumber == true && amount([word], in: measuredUnits) != nil)
    }

    private static func produceUnit(_ word: String) -> String? {
        let unit = RecipeShoppingList.canonicalUnitKey(word)
        return produceUnits.contains(unit) ? unit : nil
    }

    /// "Cloves" or "2 cloves", with nothing to say they're the spice.
    private static func isBareCloves(_ part: [String]) -> Bool {
        part.contains { $0.hasPrefix("clove") } && part.allSatisfy { cloveWords.contains($0) || $0.first?.isNumber == true }
    }

    private static func food(in part: [String], after lead: Lead?) -> (written: String, count: Double?, unit: String, leads: Bool, lead: Lead?)? {
        for (phrase, kind) in foods where phrase != ["cloves"] || !part.contains(garlic) {
            guard let start = part.indices.first(where: { Array(part[$0...].prefix(phrase.count)) == phrase }) else { continue }
            var others = Array(part[..<start] + part[(start + phrase.count)...])
            // Cloves stay cloves, to add up with another recipe's: "Garlic 2 clove", not "Garlic 2".
            let isInCloves = phrase == [garlic] && !GarlicClove.cloveWords.isDisjoint(with: part)
            let isInHeads = phrase == [garlic] && !GarlicClove.headWords.isDisjoint(with: part)
            guard !(isInCloves && isInHeads) else { return nil }
            if phrase == [garlic] { others.removeAll(where: cloveWords.contains) }
            if isInCloves { others.removeAll(where: cloveSizes.contains) }
            if isInHeads { others.removeAll { $0 == "whole" || GarlicClove.headWords.contains($0) } }
            var said: (count: Double, unit: String)?
            if counted.contains(phrase) {
                // A whole garlic is a head, not a clove.
                others.removeAll { sizes.contains($0) || ($0 == "whole" && phrase != [garlic]) }
                said = amount(others.filter { !describingWords.contains($0) }, in: units[phrase] ?? [])
            } else if let units = units[phrase] {
                if !IngredientDescriptors.packed.isDisjoint(with: others) { others.removeAll(where: IngredientDescriptors.packing.contains) }
                said = amount(others.filter { !describingWords.contains($0) && !sizes.contains($0) }, in: units)
                // "2 sugar" doesn't say two of what.
                if said?.unit.isEmpty == true { said = nil }
            }
            if said != nil { others.removeAll { !describingWords.contains($0) } }
            if phrase == ["salt"] {
                guard SaltAndPepper.isSalt(others) else { return nil }
                return ("Salt", nil, "", false, nil)
            }
            if phrase == ["pepper"] || phrase == ["peppercorns"] {
                guard let name = SaltAndPepper.pepper(phrase[0], described: others) else { return nil }
                return (name, nil, "", false, nil)
            }
            guard SaltAndPepper.isSeasoning(others[...], described: describingWords, mayCount: false), !others.contains(where: isWeight) else { return nil }
            // After the food it may be of them all: "basil, oregano and thyme (dried)".
            guard !part[start...].contains(dried) else { return nil }
            // The kind first, as a line of its own says it: "butter (unsalted)" is Unsalted Butter.
            var words = others.filter(describingWords.contains) + phrase + (isInCloves ? ["cloves"] : isInHeads ? ["head"] : [])
            var word = [dried, ground, "fresh"].first(where: others.contains)
            // "Dried thyme, 1 bunch mint": what has a bunch or weight of its own isn't the jar, nor are "basil leaves".
            if word == nil, said == nil, !(kind == .herb && phrase.last == "leaves" && phrase != ["bay", "leaves"]), let lead, lead.kind == kind {
                word = lead.word
                words.insert(lead.word, at: 0)
            }
            // Ginger alone may be the root, a jar or a flavour; fresh or cut, it's the root, whose "fresh" says nothing of the spices after it.
            if phrase == [ginger], word != ground {
                guard word != dried, !freshCuts.union(["fresh"]).isDisjoint(with: others) else { return nil }
                word = nil
            }
            return (words.joined(separator: " "), said?.count, said?.unit ?? "", !part[start...].contains(where: isAmount), kind == .other ? nil : word.map { (kind == .soldGround ? .spice : kind, $0) })
        }
        return nil
    }

    /// `line` with each amount as one word, so it survives the split into words: "1 1/2" and "one and a half" as "1½", "two" as "2", and a
    /// range as the most it says ("2-3" as `IngredientLineParser` reads one, "2 or 3" too).
    private static func withAmountsAsOneWord(_ line: String) -> String {
        let glyphs = NumberText.fractionGlyphString
        var line = NumberText.plain(line)
        // The split would read ".5 onion" as five and "1.5" as two numbers; "0.3" stays two words, so no count.
        if line.contains(".") {
            for (decimal, glyph) in [("5", "½"), ("25", "¼"), ("75", "¾")] {
                line = line.replacingOccurrences(of: #"(?<![\w.,])0?\.\#(decimal)(?!\d|\.\d)"#, with: glyph, options: .regularExpression)
                    .replacingOccurrences(of: #"(?<![\w.,])(\d+)\.\#(decimal)(?!\d|\.\d)"#, with: "$1\(glyph)", options: .regularExpression)
            }
            line = line.replacingOccurrences(of: #"(?<![\w.])\.(?=\d)"#, with: "0.", options: .regularExpression)
                .replacingOccurrences(of: #"(?<![\w.,])([1-9]\d*)\.00?(?!\d|\.\d)"#, with: "$1", options: .regularExpression)
                // A weight or volume alone: "1.3 onions" isn't clear. Two decimals at most: "1.200 g" is 1200 g on the continent.
                .replacingOccurrences(of: #"(?<![\w.,/])(\d+)\.(\d{1,2})(?= ?(?:\#(weightWords)|\#(volumeWords))\b)"#, with: "$1\(decimalMark)$2",
                                      options: .regularExpression)
        }
        // Before the words, or "one/two" would be a half.
        if line.contains("/") {
            for fraction in NumberText.fractions {
                line = line.replacingOccurrences(of: #"(?<![\d/.])\#(fraction.top)/\#(fraction.bottom)(?![\d/])"#, with: String(fraction.glyph),
                                                 options: .regularExpression)
            }
        }
        if line.contains("half") {
            line = line.replacingOccurrences(of: #"\b(?:one|1)[ -]half\b"#, with: "½", options: .regularExpression)
        }
        for (index, word) in countingWords.enumerated() where line.contains(word) {
            line = line.replacingOccurrences(of: #"\b\#(word)\b"#, with: String(index + 1), options: .regularExpression)
        }
        if line.contains("half") {
            line = line.replacingOccurrences(of: #"(?<=\d) and a half\b"#, with: "½", options: .regularExpression)
                .replacingOccurrences(of: #"\bhalf\b"#, with: "½", options: .regularExpression)
        }
        // Most lines have a comma and no number ("garlic, minced"): skip the slower rewriting.
        guard line.contains(where: \.isNumber) else { return line }
        let number = #"(?:\d+[\#(glyphs)]?|[\#(glyphs)])"#
        return NumberText.joiningDashedFractions(line)
            .replacingOccurrences(of: #"(\d) +(?=[\#(glyphs)])"#, with: "$1", options: .regularExpression)
            // For the counted foods alone: "1/2 of a pepper" may be the vegetable.
            .replacingOccurrences(of: #"([\#(glyphs)])(?: of)? an?(?= (?:\w+ ){0,2}(?:garlic|cloves?|heads?|bulbs?|bay|onions?|lemons?|limes?)\b)"#, with: "$1", options: .regularExpression)
            .replacingOccurrences(of: #"([\#(glyphs)])(?: of)? an?(?= (?:\w+ )?(?:bunch|handful|stick|\#(volumeWords)|\#(weightWords))\b)"#, with: "$1", options: .regularExpression)
            .replacingOccurrences(of: #"(?<![\w./-]|\d,)\#(number)\s*(?:[-–—]|\bto\b|\bor\b)\s*(?=\#(number)(?!\d|[.,/-]\d))"#, with: "",
                                  options: .regularExpression)
    }

    /// 1.5 for "1½", 1.3 for a marked "1.3", 1 for "a" and "an"; nil for a word that isn't a number alone.
    private static func number(_ word: String) -> Double? {
        if word == "a" || word == "an" { return 1 }
        if word.contains(decimalMark) { return Double(word.replacingOccurrences(of: String(decimalMark), with: ".")) }
        guard let last = word.last, let part = NumberText.fractionValues[last] else { return Int(word).map(Double.init) }
        return word.count == 1 ? part : Int(word.dropLast()).map { Double($0) + part }
    }

    /// "100g", more than one of it to buy, unlike "1tsp".
    private static func isWeight(_ word: String) -> Bool {
        guard word.first?.isNumber == true else { return false }
        return !["", "tsp", "tbsp"].contains(String(word.drop { !$0.isLetter }))
    }
}
