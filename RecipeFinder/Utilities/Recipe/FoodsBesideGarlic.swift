import Foundation

/// "200g rice, 2 cloves garlic" is two things to buy, though `SeasoningLine` doesn't know rice. Garlic or ginger with an amount of its own
/// is a food and no flavour, so the line splits at its commas, whatever the first food is. A later part is a food when the catalogue has it, or
/// when it has an amount and an aisle; any other ("rinsed", "skin on") stays a note on the food before it.
enum FoodsBesideGarlic {
    private static let roots: Set<String> = ["garlic", "ginger"]
    /// What may stand beside the garlic's or ginger's name and leave it the fresh one.
    private static let freshWords = IngredientDescriptors.packing.union(IngredientDescriptors.degrees).union(IngredientDescriptors.cuts)
        .union(GarlicClove.cloveWords).union(GarlicClove.headWords)
        .union(["fresh", "root", "of", "small", "medium", "large", "fat", "plump", "big", "whole", "peeled", "crushed", "grated"])
        .union(["cm", "mm", "inch", "inches", "piece", "pieces", "slice", "slices", "thumb", "knob", "sized"])
    /// Any of these may make a food stand in for another one anywhere in the line.
    private static let choiceWords: Set<String> = ["either", "instead", "alternatively", "substitute", "whichever"]
    /// "2 cloves garlic, or more to taste" is no choice of foods.
    private static let orMore = #",?\s+or\s+(?:(?:(?:a\s+(?:few|little|bit)\s+)?(?:more|less)|so)(?:\s+(?:to\s+taste|as\s+needed|if\s+needed))?|to\s+taste|as\s+needed)(?=\s*(?:[,;]|$))"#
    /// The size or cut of each piece of the food before: "150g each", "each about 5 to 6 oz", "each cut in half", but not "1 tsp each cumin and coriander".
    private static let noteOnEach: String = "^" + onEach
    /// "2 salmon fillets 150g each", with no comma before the size.
    private static let foodWithNoteOnEach = #"^[^,;]*\p{L}\s+"# + onEach
    private static let onEach: String = {
        let about = #"(?:(?:about|around|roughly|approx\.?|approximately|weighing)\s+|~\s*)*"#
        let number = #"[\d\#(NumberText.fractionGlyphString)][\d\#(NumberText.fractionGlyphString)\s./–-]*"#
        let measure = number + #"\s*(?:(?:fl\.?\s+)?\p{L}+(?:\s+(?:thick|long|wide))?)?"#
        let size = about + measure + #"(?:\s*(?:/|to\b|or\b|[–-])\s*"# + measure + ")?"
        let cut = #"(?:(?:finely|roughly|thinly)\s+)?(?:cut|halved|quartered|sliced|chopped|diced|torn|peeled|trimmed|deseeded)\b.*"#
        return "(?:" + size + #"\s*\beach|each\s+(?:"# + size + "|" + cut + "))$"
    }()
    /// Not the comma of "1,000g" or "0,5", nor one in a bracket.
    private static let comma = #"(?:(?<!\d)[,;]|[,;](?!\d))(?![^()]*\))"#
    /// "And" before an amount: "rice and 2 cloves garlic", but not "rice and beans".
    private static let joinedAmount = #"(?<=[\p{L})])\s*(?:\b(?:and|plus)\b|[&+])(?=\s*[\d\#(NumberText.fractionGlyphString)])"#
    /// "2 or 3 cloves" is a range, no choice of foods.
    private static let orBetweenNumbers = #"(?<=\d)\s+or\s+(?=\d)"#
    /// "Thumb-sized piece of ginger" is one.
    private static let uncountedRoot = #"^(?=(?:(?:small|medium|large|big)\s+)?(?:thumb|knob|piece|chunk)\b[^,;]*\bginger\b)"#
    /// "1-inch piece of ginger" is one piece of that size, as "2cm piece ginger" is.
    private static let sizedRoot: String = {
        let number = #"(?:\d{1,2}(?:\s\d/\d|[\#(NumberText.fractionGlyphString)]|\.\d+)?|\d/\d|[\#(NumberText.fractionGlyphString)])"#
        return #"^(?:(?:an?|1)\s+)?"# + number + #"\s*-\s*(?:inch(?:es)?|[cm]m)\b[\s-]*(?:(?:piece|knob|thumb|chunk)\b\s*)?(?:of\s+)?(?=(?:(?:fresh|root|\#(SeasoningLine.cutsOfFresh))\s+)*ginger\b)"#
    }()
    /// An amount saved in one of these is the opening garlic's. A weight may be another food's, which the import lifts to the front of the
    /// line: "garlic and ginger, 500g chicken".
    private static let rootUnits: Set<String> = Set(["clove", "head", "inch", "tbsp", "tsp"].map(RecipeShoppingList.canonicalUnitKey))
    /// "2 cloves garlic and basil": the garlic has its amount, so the food after "and" is another.
    private static let joinedAfterRoot = #"^([^,;(]*\b(?:garlic|ginger))\s*(?:\b(?:and|plus)\b|[&+])\s*(\p{L}[^,;(&+]*)$"#
    /// "400g prawns and ginger": the weight is the prawns', so the ginger after "and" is another food.
    private static let rootAfterFood = #"^(.*\p{L})\s*(?:\b(?:and|plus)\b|[&+])\s*(?:(?:fresh|\#(SeasoningLine.cutsOfFresh))\s+)?((?:garlic|ginger)(?:\s+to\s+taste)?)$"#
    /// Garlic or ginger with no amount, as a part of its own: "and ginger", "fresh ginger".
    private static let bareRoot = #"^(?:(?:and|plus)\s+)?(?:(?:fresh|\#(SeasoningLine.cutsOfFresh))\s+)?(?:garlic|ginger)$"#
    private static let weightUnits: Set<String> = Set(["g", "kg", "ml", "l", "oz", "lbs"].map(RecipeShoppingList.canonicalUnitKey))
    /// "One head garlic", which the import reads no number in.
    private static let wordedCount = #"(^|[,;]\s*)(an?|one|two|three|four|five|six)(?=\s+(?:(?:small|medium|large|fat|plump|big|whole)\s+)?(?:cloves?|heads?|bulbs?)\b)"#
    private static let counts = ["a": "1", "an": "1", "one": "1", "two": "2", "three": "3", "four": "4", "five": "5", "six": "6"]
    /// What may stand with an amount that has a clause to itself and is the food's before it: "peeled 400g", "400g shelled weight".
    private static let wordsWithAmount = IngredientDescriptors.packing.union(IngredientDescriptors.degrees).union(IngredientDescriptors.cuts)
        .union(["peeled", "shelled", "cooked", "uncooked", "raw", "drained", "trimmed", "cleaned", "rinsed", "washed", "halved", "quartered", "crushed",
                "cubed", "melted", "toasted", "beaten", "ripe", "hot", "cold", "and",
                "small", "medium", "large", "big", "whole", "total", "net", "weight"])
    /// These say which to buy, and stay with the food: "peas, 200g frozen".
    static let soldAs: Set<String> = ["fresh", "frozen", "dried", "canned", "tinned"]
    /// Which to buy too, said before the food: "beef, 400g lean" is lean beef, and "beef, 400g minced" mince.
    static let kindsBeforeFood: Set<String> = ["lean", "smoked", "unsmoked", "streaky", "minced"]
    /// The pieces a food is counted in, by its aisle: "bacon, 6 rashers" is 6 bacon rashers; the count in "rice, 4 fillets" is no rice's, and left out.
    /// Steak and ribs are foods alone: "beef mince, 400g steak".
    private static let piecesByAisle: [String: Set<String>] = [
        "Meat": ["rasher", "fillet", "chop", "cutlet", "leg", "shank", "rack", "link"],
        "Poultry": ["breast", "thigh", "leg", "drumstick", "wing", "fillet"],
        "Seafood": ["fillet", "tail", "tube"],
        "Produce": ["stalk", "spear", "leaf", "cob", "ear"],
        "Herbs & Fresh Spices": ["stalk", "leaf"],
        "Grains & Pasta": ["nest"],
    ]
    /// One head of these is one to buy. Of any other food, as in "garlic, onion, 1 head", the head may be the garlic's.
    private static let soldByHead: Set<String> = ["broccoli", "cauliflower", "cabbage", "lettuce", "celery", "choi", "choy", "fennel"]
    private static let wordsWithPieces: Set<String> = ["skinless", "boneless", "thick", "thin", "skin", "bone", "on", "in"]
    /// "400g tin" and "2 x 200g packs" say what the food before comes in.
    private static let packAlone = #"^(?:\d{1,3}\s*[x×]\s*)?[\d\#(NumberText.fractionGlyphString)][\d\#(NumberText.fractionGlyphString)\s./–-]*(?:\p{L}+\s+)?"# + IngredientLineParser.packWords + "$"
    /// No seasoning to `SeasoningLine`, and a food of its own beside garlic: "garlic and chilli, 400g prawns".
    private static let chillies: Set<String> = ["chilli", "chillies", "chili", "chilis", "chilies", "chile", "chiles"]
    /// No words of the food: "and 400g spaghetti", "up to 400g spaghetti".
    private static let beforeAmount = #"^(?:(?:and|plus)\s+)?(?:(?:up\s+to|at\s+least)\s+)?"#
    /// What is done with the garlic, whatever food it names: "pounded to a paste 15g", "rubbed on bread 5g", but not "ready to eat apricots 200g".
    private static let noteOnBareRoot = #"^(?:(?:\p{L}+ed|beaten)\s+)?(?:(?:to|into|over|on|through|like)\b|size\s+of)\s+(?!\d)"#
    /// "Crushed to a paste" is the fresh one still.
    private static let crushedToPaste = #"\b(?:in)?to\s+(?:an?\s+)?(?:\p{L}+\s+)?paste\b"#
    /// With an amount, these still say something of the food before: "crushed with 1/2 tsp salt", "2 cloves reserved", "50g oil if vegan".
    private static let noteWords: Set<String> = ["with", "remaining", "reserved", "until", "only", "if", "the", "sized", "not"]
    /// Said first alone, these do too: "1 for rubbing the bread", but not "1 tbsp oil for frying" or "1 tin tuna in oil".
    private static let noteOpeners: Set<String> = ["for", "from", "in", "into", "on", "more", "x"]
    /// From the tap, unlike coconut water.
    private static let tapWater: Set<String> = ["water", "hot", "cold", "warm", "lukewarm", "boiling", "boiled", "cool", "iced", "very", "just", "or"]
    /// Garlic or ginger that isn't the fresh one, said after it: "1 tsp garlic, dried".
    private static let otherKindWords: Set<String> = ["dried", "dry", "ground", "powder", "powdered", "granules", "paste", "stem", "candied", "crystallised", "crystallized",
                                                      "pickled", "frozen", "black", "jar", "jarred"]
    /// Without these, a second measure names the food before it: "200g salmon, 2 medium salmon fillets".
    private static let measureWords = IngredientDescriptors.packing.union(IngredientDescriptors.degrees).union(IngredientDescriptors.cuts)
        .union(["small", "medium", "large", "big", "whole", "of", "cooked", "fillet", "fillets", "piece", "pieces", "or"])
    /// More than any line a cook writes; the patterns below are slow on a pasted page.
    static let longestLine = 400

    /// Each food of `written`, with its own amount; nil when it names one food, or no garlic or ginger of a said amount.
    static func foodsApart(in written: Ingredient) -> [Ingredient]? {
        let name = written.writtenName.replacingOccurrences(of: orBetweenNumbers, with: " to ", options: [.regularExpression, .caseInsensitive])
        // First, because every food comes through here and few have garlic beside them.
        guard name.count <= longestLine, roots.contains(where: name.localizedCaseInsensitiveContains),
              choiceWords.isDisjoint(with: IngredientWordMatcher.words(in: name)) else { return nil }
        let line = SeasoningLine.sayingMeasureBeforeGarlic(SeasoningLine.sayingMeasureBeforeGinger(
            name.replacingOccurrences(of: orMore, with: "", options: [.regularExpression, .caseInsensitive])))
        let clauses = parts(of: withCountsAsNumbers(line)).enumerated().flatMap { index, clause in
            // "Garlic and basil, 400g spaghetti" has no amount to tell the two apart, and the spaghetti after them does.
            splittingFoodAfterRoot(clause, hasAmount: index == 0
                && (written.baseQuantity == 0 || rootUnits.contains(RecipeShoppingList.canonicalUnitKey(written.unit))))
                .flatMap { index == 0 ? [$0] : splittingRootAfterFood($0) }
        }
        let joined = clauses.enumerated().flatMap { index, clause in
            index > 0 && saysHowItsMade(clause) ? [clause]
                : parts(of: clause.replacingOccurrences(of: joinedAmount, with: ",", options: [.regularExpression, .caseInsensitive]))
        }
        return foodsApart(joined, of: written) ?? foodsApart(clauses, of: written)
    }

    /// The same for a line as it's typed or imported, its first amount still in it.
    static func foodsApart(inLine line: String) -> [Ingredient]? {
        foodsApart(in: ingredient(from: line))
    }

    /// Whether the amount between `opening` and `following` in `line` is the garlic's or ginger's of a line that lists it apart, not the first
    /// food's: "rice, 2 cloves garlic", "tomatoes, garlic, 2 cloves, basil".
    static func measuresGarlic(in line: String, after opening: String, before following: String) -> Bool {
        // Up to the next food, so "garlic and 10g ginger" is the garlic.
        let clause = Array(IngredientWordMatcher.words(in: String(following.prefix { !",;&+(".contains($0) })).prefix { !["and", "plus"].contains($0.lowercased()) })
        let isBefore = namesFreshRoot(clause) && opening.range(of: #"(?:[,;&+]|\b(?:and|plus))\s*$"#, options: [.regularExpression, .caseInsensitive]) != nil
        let isAfter = opening.range(of: #"(?:[,;&+]|\b(?:and|plus)\b)\s*(?:garlic|ginger)\s*[,:–—-]?\s*$"#, options: [.regularExpression, .caseInsensitive]) != nil
        return (isBefore || isAfter) && foodsApart(in: Ingredient(baseQuantity: 0, unit: "", name: line))?.contains(where: isMeasuredRoot) == true
    }

    /// Whether the amount between `opening` and `rest` in `line` is a later food's, after garlic or ginger with none: "garlic, 400g spaghetti" and
    /// "garlic, spaghetti 400g", but not "garlic, 15g minced". `rest` starts at the amount.
    static func measuresFoodAfterBareRoot(in line: String, after opening: String, from rest: String) -> Bool {
        guard let comma = opening.lastIndex(where: { ",;".contains($0) }), let first = parts(of: opening).first, namesRoot(first),
              let following = parts(of: rest).first else { return false }
        let clause = (String(opening[opening.index(after: comma)...]) + following).trimmed
        guard food(in: clause, after: Ingredient(baseQuantity: 0, unit: "", name: root(in: first))) != nil
                || measuresFoodBefore(clause, in: parts(of: String(opening[..<comma]))) else { return false }
        return foodsApart(in: Ingredient(baseQuantity: 0, unit: "", name: line)) != nil
    }

    /// Whether `clause` is the amount of the last food `before` it, and that isn't the garlic that opens the line: "garlic, spaghetti, 400g".
    private static func measuresFoodBefore(_ clause: String, in before: [String]) -> Bool {
        // With the clause, as the amount may be what makes the last part a food: "garlic, 3 eggs, rice, 400g".
        guard let opening = before.first, let foods = eachFood(of: before + [clause], first: Ingredient(baseQuantity: 0, unit: "", name: opening))?.foods,
              let last = foods.last else { return false }
        if measured(last.withAmount(0, unit: ""), by: clause) != nil { return true }
        // "Garlic, 4 cod fillets, 150g each" weighs the cod, which has its count, but "garlic, 1 lemon, parsley and mint, 10g each" no lemon.
        let counted = before.last { !isPlain(IngredientWordMatcher.words(in: $0.lowercased()), beside: []) }
        return last.baseQuantity > 0 && !namesRoot(last.writtenName) && counted?.contains(where: \.isNumber) == true && isNoteOnEach(clause)
    }

    /// `food`, which has no amount, with the one `part` says alone: "400g", "peeled 400g" and "400g tin". nil when it says anything else, and for
    /// cloves and heads, which are the garlic's: "garlic and basil, 2 cloves".
    private static func measured(_ food: Ingredient, by part: String) -> Ingredient? {
        guard part.contains(where: \.isNumber), food.baseQuantity == 0, !namesRoot(food.writtenName) else { return nil }
        if part.range(of: packAlone, options: [.regularExpression, .caseInsensitive]) != nil {
            let packed = ingredient(from: "\(part) \(food.writtenName)".lowercased())
            return packed.baseQuantity > 0 ? packed : nil
        }
        // With a word after it, as a number and unit alone read as a name.
        let amount = ingredient(from: "\(part) weight".lowercased()), words = IngredientWordMatcher.words(in: amount.writtenName.lowercased())
        let unit = RecipeShoppingList.canonicalUnitKey(amount.unit)
        // "Onion and bacon, 6 rashers" and "leek and bacon, 200g smoked" measure one of the two.
        if namesTwo(food), !wordsWithAmount.union(soldAs).isSuperset(of: words) { return nil }
        if amount.baseQuantity > 0, let inPieces = inPieces(food, amount: amount, unit: unit, words: words) { return inPieces }
        guard amount.baseQuantity > 0, wordsWithAmount.union(soldAs).union(kindsBeforeFood).isSuperset(of: words) else { return nil }
        // A bare number is a count up to 19, as in garlic's bracket.
        guard amount.unit.isEmpty ? amount.baseQuantity < 20 : !["clove", "head", "inch"].map(RecipeShoppingList.canonicalUnitKey).contains(unit) else { return nil }
        let kind = words.filter(soldAs.contains)
        // By the spoon or pinch it's the seasoning, not the vegetable.
        let name = food.writtenName.lowercased() == "pepper" && RecipeShoppingList.cupboardUnits.contains(unit) ? "black pepper" : food.writtenName
        return food.withAmount(amount.baseQuantity, unit: amount.unit).renamed(([saying(words, before: name)] + kind).joined(separator: ", "))
    }

    /// `food` counted or weighed in its pieces, named as the line would be with them beside it: "6 rashers" makes "bacon" 6 "bacon rashers". nil
    /// when `words`, said with the amount, name no piece it comes in.
    private static func inPieces(_ food: Ingredient, amount: Ingredient, unit: String, words: [String]) -> Ingredient? {
        let said = words.map(EnglishPlural.singular), head = String(food.writtenName.lowercased().prefix { !",;(".contains($0) }).trimmed
        let named = IngredientWordMatcher.words(in: head).map(EnglishPlural.singular)
        guard unit.isEmpty || weightUnits.contains(unit) else { return nil }
        if unit.isEmpty, said.contains("head"), !soldByHead.isDisjoint(with: named), isPlain(words, beside: ["head"]) { return food.withAmount(amount.baseQuantity, unit: "") }
        let aisle = CategoryClassifier.categorize(head)
        // A knob is about a spoonful, and bought as one.
        if unit.isEmpty, said.contains("knob"), aisle == "Oils & Fats", named.contains("butter"), isPlain(words, beside: ["knob"]) { return food.withAmount(amount.baseQuantity, unit: "tbsp") }
        // "4 breast fillets" names two, and both stay in the name.
        let comesIn = piecesByAisle[aisle] ?? []
        let pieces = words.filter { comesIn.contains(EnglishPlural.singular($0)) }, counted = Set(pieces.map(EnglishPlural.singular))
        // "Chicken thighs, 4 drumsticks" is two cuts.
        guard !pieces.isEmpty, isPlain(words, beside: counted), comesIn.isDisjoint(with: named) || counted.isSubset(of: named) else { return nil }
        let name = counted.isSubset(of: named) ? head : ([EnglishPlural.singular(head)] + pieces).joined(separator: " ")
        let notes = [String(food.writtenName.dropFirst(head.count))] + words.filter(soldAs.contains).map { ", \($0)" }
        return food.withAmount(amount.baseQuantity, unit: amount.unit).renamed(saying(words, before: name) + notes.joined())
    }

    private static func namesTwo(_ food: Ingredient) -> Bool {
        food.writtenName.range(of: #"&|\+|\band\b"#, options: [.regularExpression, .caseInsensitive]) != nil
    }

    /// `name` with the kinds among `words` it doesn't say yet.
    private static func saying(_ words: [String], before name: String) -> String {
        let named = IngredientWordMatcher.words(in: name.lowercased())
        return (words.filter { kindsBeforeFood.contains($0) && !named.contains($0) } + [name]).joined(separator: " ")
    }

    private static func isPlain(_ words: [String], beside pieces: Set<String>) -> Bool {
        wordsWithAmount.union(soldAs).union(kindsBeforeFood).union(wordsWithPieces).isSuperset(of: words.filter { !pieces.contains(EnglishPlural.singular($0)) })
    }

    private static func withCountsAsNumbers(_ line: String) -> String {
        guard let count = line.range(of: wordedCount, options: [.regularExpression, .caseInsensitive]) else { return line }
        let said = String(line[count]), word = said.drop { !$0.isLetter }
        return line.replacingCharacters(in: count, with: said.dropLast(word.count) + (counts[word.lowercased()] ?? String(word)))
    }

    /// "400g prawns" and "ginger" for "400g prawns and ginger". By weight alone: "1 tbsp honey and ginger" may be one jar.
    private static func splittingRootAfterFood(_ clause: String) -> [String] {
        let options: String.CompareOptions = [.regularExpression, .caseInsensitive]
        guard clause.range(of: rootAfterFood, options: options) != nil else { return [clause] }
        let two = clause.replacingOccurrences(of: rootAfterFood, with: "$1\n$2", options: options).components(separatedBy: "\n")
        let food = ingredient(from: two[0]), words = IngredientWordMatcher.words(in: two[0].lowercased())
        guard food.baseQuantity > 0, weightUnits.contains(RecipeShoppingList.canonicalUnitKey(food.unit)),
              Set(["and", "or", "with", "in", "plus"]).isDisjoint(with: words), !two[0].contains(where: { "&+".contains($0) }) else { return [clause] }
        return two
    }

    private static func parts(of line: String) -> [String] {
        line.replacingOccurrences(of: comma, with: "\n", options: .regularExpression).components(separatedBy: "\n").map(\.trimmed).filter { !$0.isEmpty }
    }

    /// "2 cloves garlic" and "basil" for "2 cloves garlic and basil". A seasoning alone: "garlic and herb butter" is one food, and "garlic and
    /// onion powder" two powders; "ginger and cloves" stays whole, as cloves alone would read as garlic's. `hasAmount` when the line's saved amount is this clause's, or it has none.
    private static func splittingFoodAfterRoot(_ clause: String, hasAmount: Bool) -> [String] {
        let options: String.CompareOptions = [.regularExpression, .caseInsensitive]
        guard clause.range(of: joinedAfterRoot, options: options) != nil else { return [clause] }
        let two = clause.replacingOccurrences(of: joinedAfterRoot, with: "$1\n$2", options: options).components(separatedBy: "\n")
        let root = ingredient(from: two[0]), words = IngredientWordMatcher.words(in: two[1].lowercased())
        guard hasAmount ? namesFreshRoot(IngredientWordMatcher.words(in: two[0].lowercased())) : isMeasuredRoot(root),
              otherKindWords.union(GarlicClove.cloveWords).isDisjoint(with: words),
              roots.contains(two[1].lowercased()) || chillies.contains(two[1].lowercased()) || SeasoningLine.isSeasoning(two[1]) else { return [clause] }
        return two
    }

    /// "2 cloves garlic" for "garlic" and "2 cloves" between commas. Not where every other part is a seasoning or the line names a whole spice:
    /// there the cloves may be the spice too.
    private static func withClovesBesideGarlic(_ parts: [String]) -> [String] {
        guard !SeasoningLine.namesWholeSpice(parts.joined(separator: " ")), parts.contains(where: { !isCloves($0) && !SeasoningLine.isSeasoning($0) }) else { return parts }
        return parts.reduce(into: []) { joined, part in
            if isCloves(part), let garlic = joined.last, garlic.lowercased() == "garlic" { joined[joined.count - 1] = "\(part) \(garlic)" } else { joined.append(part) }
        }
    }

    private static func isCloves(_ part: String) -> Bool {
        part.range(of: #"^[\d\#(NumberText.fractionGlyphString)]\S*\s+(?:\p{L}+\s+)?cloves?$"#, options: [.regularExpression, .caseInsensitive]) != nil
    }

    private static func foodsApart(_ written: [String], of first: Ingredient) -> [Ingredient]? {
        let parts = withClovesBesideGarlic(written)
        guard parts.count > 1, let read = eachFood(of: parts, first: first) else { return nil }
        var foods = read.foods
        // Seasonings alone are `SeasoningLine`'s to split, or to leave whole, but it doesn't read "olive oil, 2 tbsp" or "onions, red".
        guard foods.count > 1, read.isReadAcrossCommas || foods.contains(where: isOtherFood) else { return nil }
        if !foods.contains(where: isMeasuredRoot) {
            guard isMeasuredRoot(foods[0].withAmount(1, unit: "")), foods.contains(where: { $0.baseQuantity > 0 }) else { return nil }
            // "Crushed garlic" with no amount would list under that name, beside another recipe's garlic.
            let name = foods[0].writtenName, head = name.prefix { !",;(".contains($0) }
            foods[0] = foods[0].renamed(root(in: String(head)) + name.dropFirst(head.count))
        }
        // Beside salt it's the seasoning, as in "salt, pepper".
        guard foods.contains(where: { $0.writtenName.localizedCaseInsensitiveContains("salt") }) else { return foods }
        return foods.map { $0.baseQuantity == 0 && $0.writtenName.lowercased() == "pepper" ? $0.renamed("black pepper") : $0 }
    }

    /// The foods `parts` name, `first` for the opening one, each with the notes after it, and whether a part was the amount or kind of the one before; nil
    /// where which to buy isn't said.
    private static func eachFood(of parts: [String], first: Ingredient) -> (foods: [Ingredient], isReadAcrossCommas: Bool)? {
        guard let opening = parts.first else { return nil }
        var foods = [openingFood(opening, of: first)], isReadAcrossCommas = false, followsAmountAlone = false
        guard !isChoiceWithRoot(opening), !sharesAmount(opening) || (first.baseQuantity > 0 && !namesRoot(opening)
            && opening.range(of: foodWithNoteOnEach, options: [.regularExpression, .caseInsensitive]) != nil) else { return nil }
        for (index, part) in parts.enumerated().dropFirst() {
            let previous = foods[foods.count - 1]
            // "Beans, kidney, 400g" is one food, and the amount its own.
            if previous.baseQuantity == 0, !namesRoot(previous.writtenName), let kind = named(previous.writtenName, as: part) {
                foods[foods.count - 1] = previous.renamed(kind)
                isReadAcrossCommas = true
                continue
            }
            // Beside a food with an amount it may be the kind, "1 tin tomatoes, plum, 400g", or another food: "1 onion, rice, 400g". "Cheese" and
            // "fish" are foods when their kind follows: "1 onion, cheese, cheddar, 200g".
            let following = parts[(index + 1)...], isSaidWithKind = following.first.map { named(part, as: $0) != nil } == true
            let isOther = isOtherFood(part, after: previous, parts[index - 1])
                || (isSaidWithKind && !KindOfFood.isFood(IngredientWordMatcher.words(in: part.lowercased()).map(EnglishPlural.singular)))
            // A kind said with its preparation leaves the amount to its food: "cheese, cheddar, grated, 200g".
            let amount = following.dropFirst(isSaidWithKind ? 1 : 0).first { !isOther || !isPreparation($0) }
            let isMeasuredNext = (previous.baseQuantity == 0 || followsAmountAlone || isOther) && !part.contains(where: \.isNumber)
                && amount.map { measured(ingredient(from: part), by: $0) != nil } == true
            if sharesAmount(part) {
                // "Garlic, ginger, 15g each" gives the amount to both.
                guard previous.baseQuantity > 0, isNoteOnEach(part) else { return nil }
            } else if isChoiceWithRoot(part) || isUnclearChoice(part, after: foods) {
                return nil
            }
            // The opening food's amount is the line's, and saved with it.
            if foods.count > 1, let measured = measured(previous, by: part) {
                foods[foods.count - 1] = measured
                isReadAcrossCommas = true
                followsAmountAlone = true
                continue
            }
            followsAmountAlone = false
            if let food = food(in: part, after: previous, isMeasuredNext: isMeasuredNext) { foods.append(food); continue }
            // Garlic or ginger alone is no note on the food before it: "garlic, 400g spaghetti, ginger to taste".
            let plain = SaltAndPepper.withoutUse(part.lowercased()).trimmed
            if !namesRoot(previous.writtenName), plain.range(of: bareRoot, options: .regularExpression) != nil { foods.append(ingredient(from: root(in: plain))); continue }
            let last = foods.removeLast()
            foods.append(last.renamed("\(last.writtenName), \(part)"))
        }
        return (foods, isReadAcrossCommas)
    }

    /// "Rinsed" and "peeled and diced", which may come between a food and its amount: "rice, rinsed, 400g".
    private static func isPreparation(_ part: String) -> Bool {
        let words = IngredientWordMatcher.words(in: part.lowercased())
        return !words.isEmpty && wordsWithAmount.union(["soaked"]).isSuperset(of: words)
    }

    private static func named(_ food: String, as part: String) -> String? {
        guard !food.contains(where: { ",;(".contains($0) }) else { return nil }
        return KindOfFood.named(IngredientWordMatcher.words(in: food.lowercased()), as: IngredientWordMatcher.words(in: part.lowercased()))
    }

    /// Whether `part` is no kind of `food`, nor of `partBefore`, which may be a food dropped for want of an amount: "1 onion, beans, kidney, 400g".
    private static func isOtherFood(_ part: String, after food: Ingredient, _ partBefore: String) -> Bool {
        [food.writtenName, partBefore].allSatisfy { said in
            !KindOfFood.mayBeKind(IngredientWordMatcher.words(in: part), of: IngredientWordMatcher.words(in: String(said.prefix { !",;(".contains($0) })))
        }
    }

    /// `first` by the name its clause gives it; "1-inch piece ginger" is one, as the import reads no amount there.
    private static func openingFood(_ opening: String, of first: Ingredient) -> Ingredient {
        guard first.baseQuantity == 0 else { return first.renamed(opening) }
        guard let size = opening.range(of: sizedRoot, options: [.regularExpression, .caseInsensitive]) else {
            // "Garlic, 1 head, 400g spaghetti" comes here as "1 head garlic".
            let read = ingredient(from: opening)
            return isMeasuredRoot(read) ? read : first.renamed(opening)
        }
        return Ingredient(baseQuantity: 1, unit: "", name: String(opening[size.upperBound...]))
    }

    /// Whether `line` opens with a piece of ginger and lists other foods, so the first amount in it is one of theirs: "1-inch piece ginger, 200g rice".
    static func opensWithSizedRoot(_ line: String) -> Bool {
        line.range(of: sizedRoot, options: [.regularExpression, .caseInsensitive]) != nil && foodsApart(in: Ingredient(baseQuantity: 0, unit: "", name: line)) != nil
    }

    /// "2 cloves garlic or 1 tsp garlic powder": which to buy isn't said.
    private static func isChoiceWithRoot(_ part: String) -> Bool {
        namesRoot(part) && IngredientWordMatcher.words(in: part.lowercased()).contains("or")
    }

    private static func root(in name: String) -> String {
        name.localizedCaseInsensitiveContains("garlic") ? "garlic" : "ginger"
    }

    private static func namesRoot(_ text: String) -> Bool {
        !roots.isDisjoint(with: IngredientWordMatcher.words(in: text.lowercased()))
    }

    /// A choice that reaches past its own commas, so which foods to buy isn't said.
    private static func isUnclearChoice(_ part: String, after foods: [Ingredient]) -> Bool {
        let words = IngredientWordMatcher.words(in: SaltAndPepper.withoutUse(part.lowercased()))
        guard let or = words.lastIndex(of: "or"), let previous = foods.last else { return false }
        let isAfterRoot = namesRoot(previous.writtenName)
        // "1 tsp garlic, powder or granules" isn't the fresh one.
        if isAfterRoot, !otherKindWords.isDisjoint(with: words) { return true }
        if opensWithOr(part) {
            // "200g chicken, 200g tofu, or 200g prawns" is one of three, but garlic is no choice beside parsley: "2 cloves garlic, parsley, or basil".
            return isAfterRoot || (foods.count > 1 && !namesRoot(foods[foods.count - 2].writtenName))
        }
        // "500ml chicken, beef or vegetable stock" is a stock, and the chicken no food of its own.
        let isOfOneKind = part.first?.isLetter == true && words.count - or > 2 && CategoryClassifier.categorize(words.joined(separator: " ")) != "Other"
        return isOfOneKind && foods.count > 1 && !isAfterRoot
    }

    private static func opensWithOr(_ part: String) -> Bool {
        part.range(of: #"^or\b"#, options: [.regularExpression, .caseInsensitive]) != nil
    }

    private static func isNoteOnEach(_ part: String) -> Bool {
        part.range(of: noteOnEach, options: [.regularExpression, .caseInsensitive]) != nil
    }

    private static func sharesAmount(_ part: String) -> Bool {
        IngredientWordMatcher.words(in: part.lowercased()).contains("each")
    }

    /// The food a later part names, nil for a note on `previous`. `isMeasuredNext` when the part after it is an amount alone, which only a food has:
    /// "spaghetti, 400g, prawns, 200g".
    private static func food(in part: String, after previous: Ingredient, isMeasuredNext: Bool = false) -> Ingredient? {
        // Another choice for the food before, or its size: "1 onion, or 2 shallots", "2 salmon fillets, 150g each".
        guard !opensWithOr(part), !sharesAmount(part) else { return nil }
        let said = part.replacingOccurrences(of: beforeAmount, with: "", options: [.regularExpression, .caseInsensitive])
            .replacingOccurrences(of: sizedRoot, with: "1 ", options: [.regularExpression, .caseInsensitive])
            .replacingOccurrences(of: uncountedRoot, with: "1 ", options: [.regularExpression, .caseInsensitive])
        let food = ingredient(from: SaltAndPepper.withoutUse(SoldDried.withPlainAmount(said).lowercased())), words = IngredientWordMatcher.words(in: food.writtenName)
        let before = IngredientWordMatcher.words(in: String(previous.writtenName.lowercased().prefix { !",;(".contains($0) }))
        let isAfterRoot = namesFreshRoot(before)
        // "20g garlic, about 4 cloves" and "1 tbsp minced garlic, about 3 cloves garlic" say how much again.
        if isAfterRoot, freshWords.union(roots.intersection(before)).isSuperset(of: words) { return nil }
        if isAfterRoot, previous.baseQuantity == 0, saysMoreOfBareRoot(part, isGarlic: before.contains("garlic")) { return nil }
        if isMeasuredRoot(food) { return food }
        guard !saysHowItsMade(said), !isNote(words), !saysAgain(words, before), !SoldDried.isKind(words, of: before) else { return nil }
        if SaltAndPepper.names(in: said) != nil || SeasoningLine.seasonings(in: said) != nil || SeasoningLine.isSeasoning(said) { return food }
        let hasAisle = CategoryClassifier.categorize(food.writtenName) != "Other"
        if food.baseQuantity > 0 { return hasAisle || SoldDried.namesAnotherFood(said) ? food : nil }
        if isMeasuredNext, hasAisle, !wordsWithAmount.union(soldAs).isSuperset(of: words) { return food }
        // With no amount it may be the kind of the food before it: "500g pasta, penne". Garlic has none: "2 cloves garlic, parmesan".
        return isAfterRoot && ((hasAisle && words.count <= 2 && freshWords.isDisjoint(with: words)) || SoldDried.namesAnotherFood(said)) ? food : nil
    }

    /// What follows garlic with no amount and is its own: "20g, about 4 cloves", "2 tiny cloves", "15g paste", "2 frozen cubes",
    /// "crushed to a paste 15g" and "juice of a 20g piece".
    private static func saysMoreOfBareRoot(_ part: String, isGarlic: Bool) -> Bool {
        let said = IngredientWordMatcher.words(in: part.lowercased())
        if isGarlic, !GarlicClove.cloveWords.isDisjoint(with: said) { return true }
        if part.range(of: noteOnBareRoot, options: [.regularExpression, .caseInsensitive]) != nil { return true }
        let named = IngredientWordMatcher.words(in: ingredient(from: part).writtenName.lowercased())
        return freshWords.union(otherKindWords).union(["cube", "cubes", "to", "into", "a", "as", "and", "juice", "from", "squeezed"]).isSuperset(of: named)
    }

    /// "Tossed in 2 tbsp flour and 1 tsp paprika" is one note, unlike "1 tin tuna in oil".
    private static func saysHowItsMade(_ clause: String) -> Bool {
        clause.first?.isNumber == false && !Set(["in", "with"]).isDisjoint(with: IngredientWordMatcher.words(in: clause.lowercased()))
    }

    private static func isNote(_ words: [String]) -> Bool {
        !noteWords.isDisjoint(with: words) || words.first.map(noteOpeners.contains) == true || (words.last == "water" && tapWater.isSuperset(of: words))
            || words == ["juice"] || words == ["zest"]
    }

    /// The food before in a second measure: "800g potatoes, 4 medium potatoes".
    private static func saysAgain(_ words: [String], _ before: [String]) -> Bool {
        func key(_ words: [String]) -> [String] { words.filter { !measureWords.contains($0) }.map(EnglishPlural.singular) }
        return key(words) == key(before)
    }

    private static func isOtherFood(_ food: Ingredient) -> Bool {
        roots.isDisjoint(with: IngredientWordMatcher.words(in: food.writtenName)) && SeasoningLine.seasonings(in: food.writtenName) == nil
            && SaltAndPepper.names(in: food.writtenName) == nil && !SeasoningLine.isSeasoning(food.writtenName)
    }

    private static func ingredient(from line: String) -> Ingredient {
        let read = IngredientLineParser.parse(line)
        return Ingredient(baseQuantity: read.quantity, unit: read.unit, name: read.name)
    }

    private static func isMeasuredRoot(_ food: Ingredient) -> Bool {
        food.baseQuantity > 0 && otherKindWords.isDisjoint(with: IngredientWordMatcher.words(in: food.writtenName.lowercased()
            .replacingOccurrences(of: crushedToPaste, with: "", options: .regularExpression)))
            && namesFreshRoot(IngredientWordMatcher.words(in: String(food.writtenName.prefix { !",;(".contains($0) })))
    }

    private static func namesFreshRoot(_ words: [String]) -> Bool {
        let named = words.filter { !freshWords.contains($0) }
        return named.count == 1 && roots.isSuperset(of: named)
    }
}
