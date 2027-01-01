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
    /// Any of these may make one food stand in for another, or share an amount: "garlic (10g) or ginger", "15g each".
    private static let choiceWords: Set<String> = ["or", "each", "either", "instead", "alternatively", "substitute", "whichever"]
    /// Not the comma of "1,000g" or "0,5", nor one in a bracket.
    private static let comma = #"(?:(?<!\d)[,;]|[,;](?!\d))(?![^()]*\))"#
    /// "And" before an amount: "rice and 2 cloves garlic", but not "rice and beans".
    private static let joinedAmount = #"(?<=[\p{L})])\s*(?:\b(?:and|plus)\b|[&+])(?=\s*[\d\#(NumberText.fractionGlyphString)])"#
    /// "2 or 3 cloves" is a range, no choice of foods.
    private static let orBetweenNumbers = #"(?<=\d)\s+or\s+(?=\d)"#
    /// "Thumb-sized piece of ginger" is one.
    private static let uncountedRoot = #"^(?=(?:(?:small|medium|large|big)\s+)?(?:thumb|knob|piece|chunk)\b[^,;]*\bginger\b)"#
    /// With an amount, these still say something of the food before: "crushed with 1/2 tsp salt", "1 for rubbing the bread", "2 cloves reserved".
    private static let noteWords: Set<String> = ["with", "for", "from", "in", "into", "on", "only", "extra", "more", "remaining", "reserved", "until", "water"]

    /// Each food of `written`, with its own amount; nil when it names one food, or no garlic or ginger of a said amount.
    static func foodsApart(in written: Ingredient) -> [Ingredient]? {
        let name = written.writtenName.replacingOccurrences(of: orBetweenNumbers, with: " to ", options: [.regularExpression, .caseInsensitive])
        // First, because every food comes through here and few have garlic beside them.
        guard roots.contains(where: name.localizedCaseInsensitiveContains),
              choiceWords.isDisjoint(with: IngredientWordMatcher.words(in: name)) else { return nil }
        let line = SeasoningLine.sayingMeasureBeforeGarlic(SeasoningLine.sayingMeasureBeforeGinger(name))
        return foodsApart(parts(of: line.replacingOccurrences(of: joinedAmount, with: ",", options: [.regularExpression, .caseInsensitive])), of: written)
            ?? foodsApart(parts(of: line), of: written)
    }

    /// The same for a line as it's typed or imported, its first amount still in it.
    static func foodsApart(inLine line: String) -> [Ingredient]? {
        foodsApart(in: ingredient(from: line))
    }

    /// Whether the text after an amount opens with the garlic or ginger it measures, in a line that lists it apart: "rice, 2 cloves garlic".
    static func measuresGarlic(_ following: String, in line: String) -> Bool {
        let clause = IngredientWordMatcher.words(in: String(following.prefix { !",;&+(".contains($0) }))
        return namesFreshRoot(clause) && foodsApart(in: Ingredient(baseQuantity: 0, unit: "", name: line)) != nil
    }

    private static func parts(of line: String) -> [String] {
        line.replacingOccurrences(of: comma, with: "\n", options: .regularExpression).components(separatedBy: "\n").map(\.trimmed).filter { !$0.isEmpty }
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
        guard parts.count > 1, let opening = parts.first else { return nil }
        var foods = [first.renamed(opening)]
        for part in parts.dropFirst() {
            if let food = food(in: part, after: foods[foods.count - 1]) { foods.append(food); continue }
            let last = foods.removeLast()
            foods.append(last.renamed("\(last.writtenName), \(part)"))
        }
        // Seasonings alone are `SeasoningLine`'s to split, or to leave whole.
        guard foods.count > 1, foods.contains(where: isMeasuredRoot), foods.contains(where: isOtherFood) else { return nil }
        // Beside salt it's the seasoning, as in "salt, pepper".
        guard foods.contains(where: { $0.writtenName.localizedCaseInsensitiveContains("salt") }) else { return foods }
        return foods.map { $0.baseQuantity == 0 && $0.writtenName.lowercased() == "pepper" ? $0.renamed("black pepper") : $0 }
    }

    /// The food a later part names, nil for a note on `previous`.
    private static func food(in part: String, after previous: Ingredient) -> Ingredient? {
        let said = part.replacingOccurrences(of: #"^(?:and|plus)\s+"#, with: "", options: [.regularExpression, .caseInsensitive])
            .replacingOccurrences(of: uncountedRoot, with: "1 ", options: [.regularExpression, .caseInsensitive])
        let food = ingredient(from: SaltAndPepper.withoutUse(SoldDried.withPlainAmount(said).lowercased())), words = IngredientWordMatcher.words(in: food.writtenName)
        if isMeasuredRoot(food) { return food }
        // "2 cloves" alone are the garlic's before them.
        guard !isCloves(part), noteWords.isDisjoint(with: words), !SoldDried.isKind(words, of: IngredientWordMatcher.words(in: previous.writtenName)) else { return nil }
        if SaltAndPepper.names(in: said) != nil || SeasoningLine.seasonings(in: said) != nil { return food }
        return (food.baseQuantity > 0 && CategoryClassifier.categorize(food.writtenName) != "Other") || SoldDried.namesAnotherFood(said) ? food : nil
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
        food.baseQuantity > 0 && namesFreshRoot(IngredientWordMatcher.words(in: String(food.writtenName.prefix { !",;(".contains($0) })))
    }

    private static func namesFreshRoot(_ words: [String]) -> Bool {
        let named = words.filter { !freshWords.contains($0) }
        return named.count == 1 && roots.isSuperset(of: named)
    }
}
