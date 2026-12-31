import Foundation

struct IngredientNameFormatter {
    
    private static let preparationKeywords = IngredientDescriptors.preparation.union([
        "cut", "bite-sized", "pieces", "cubed", "julienned",
        "boneless", "skinless", "trimmed", "peeled", "seeded",
        "cooked", "room temperature", "softened", "melted", "beaten"
    ])

    /// Words that only say how the food is prepared when nothing else is left ("thawed", "drained and rinsed"); before a
    /// food they stay ("crushed tomatoes", "dry sherry").
    private static let noteWords: Set<String> = preparationKeywords.union([
        "and", "or", "then", "well", "finely", "roughly", "coarsely", "thinly", "lightly", "freshly", "thawed",
        "defrosted", "drained", "rinsed", "washed", "patted", "dry", "cleaned", "pitted", "deveined", "halved",
        "quartered", "crushed", "torn", "partially", "undrained", "room", "temperature", "optional", "divided",
        "bone-in", "skin-on", "low", "sodium", "reserved", "unsweetened", "unsalted", "+",
    ])

    /// What joins two descriptors ("fresh or frozen", "boneless + skinless").
    private static let joiners: Set<String> = ["and", "or", "+", "-", "–"]

    /// Words that open a note after a comma ("to taste", "cut into chunks", "rinsed under cold water").
    private static let noteOpeners: Set<String> = [
        "as", "at", "before", "for", "from", "if", "in", "into", "not", "overnight", "plus", "to", "under", "until",
        "with", "without",
    ]

    /// Note words that say which kind to buy ("tomatoes, canned", "butter, unsalted").
    private static let buyingWords: Set<String> = [
        "fresh", "dried", "frozen", "canned", "boneless", "skinless", "bone-in", "skin-on", "low", "sodium", "unsweetened",
        "unsalted", "cooked", "pitted", "instant",
    ]
    /// Prep for most foods ("garlic, crushed"), but another product for these ("tomatoes, crushed").
    private static let soldAsFoods: [String: [String]] = [
        "crushed": ["chilli", "chili", "chile", "red pepper", "tomato", "pineapple"],
        "grated": ["coconut"],
        "minced": ["soya", "soy", "quorn"],
        "seeded": ["bread", "bun", "roll", "loaf"],
        "shredded": ["coconut"],
    ]
    /// Meat sold ready minced or shredded that `DietaryInference` doesn't list.
    private static let moreMeats = ["rabbit", "goose"]

    /// Uses that may follow "and" or "or" in a note ("for coating and frying"). Closed: "dressing" and "icing" are foods.
    private static let useVerbs: Set<String> = [
        "air-frying", "baking", "basting", "boiling", "brushing", "coating", "cooking", "deep-frying", "drizzling",
        "dipping", "dusting", "finishing", "frying", "garnish", "garnishing", "greasing", "grilling", "kneading", "roasting", "rolling",
        "searing", "serve", "serving", "shaping", "sprinkling", "tossing",
    ]
    /// What may bring a second food into a use note ("for greasing plus flour", "to season with pepper").
    private static let secondFoodOpeners = joiners.union(["plus", "then", "with"])
    /// Diets a swap is written for ("for vegan oat milk", "for gluten free tamari").
    private static let dietWords: Set<String> = [
        "coeliac", "coeliacs", "free", "non-dairy", "plant-based", "vegan", "vegans", "vegetarian", "vegetarians", "veggie",
    ]

    /// What a food is packed in or without ("in juice", "without added salt"), and the words that come before those.
    private static let packingWords: Set<String> = [
        "juice", "water", "brine", "oil", "syrup", "salt", "sugar", "skin", "bones", "stones",
    ]
    private static let packingQualifiers: Set<String> = [
        "added", "fruit", "heavy", "its", "light", "natural", "olive", "own", "spring", "sunflower", "vegetable", "100",
    ]
    /// Words behind a packing note that carry it on ("in water no salt added", "in oil of choice", "in a water bath").
    private static let packingNoteEndings: Set<String> = [
        "added", "bath", "instead", "no", "of", "over", "preferably", "rather", "til", "till",
    ]
    /// What the packing may be ("in water lightly salted"); before a food they stay ("salted peanuts").
    private static let packingStates: Set<String> = ["salted", "slightly", "sweetened"]
    /// Foods that open with a packing word ("in water water chestnuts"). Closed: other packing words in a row are more
    /// packing ("in water salt tuna").
    private static let foodsOpeningWithPacking: [String: Set<String>] = [
        "salt": ["cod"],
        "sugar": ["snap", "snaps"],
        "water": ["chestnut", "chestnuts"],
    ]

    /// Brackets read per name; each pass rereads the name, so a damaged one with thousands must not stall a list.
    private static let maxBrackets = 5

    /// "70%", "1 1/2 %" or "70-75 per cent" at the start of a name: which kind to buy, not how many.
    static let leadingPercentage = #"^(?:\d+\s+\d+/\d+|\d+(?:[./,]\d+)?(?:\s*[-–]\s*\d+(?:[.,]\d+)?)?)\s*(?:%|per\s?cent\b)"#

    // NSRegularExpression is expensive to construct — cache once instead of allocating per ingredient row.
    private static let leadingRangeRegex = try? NSRegularExpression(pattern: #"^[-–]\s+"#, options: [])
    /// Every unit spelling (`UnitConversion.unitSynonyms`, the one home), longest first so "tablespoons" beats "tbsp"
    /// and "fl oz" beats "oz"; an abbreviation may end in a dot ("tbsp."). Needs whitespace after, so "l" never eats "lemons".
    private static let qtyUnitRegex: NSRegularExpression? = {
        let units = UnitConversion.unitSynonyms.keys
            .sorted { $0.count != $1.count ? $0.count > $1.count : $0 < $1 }
            .map { NSRegularExpression.escapedPattern(for: $0) }
            .joined(separator: "|")
        return try? NSRegularExpression(pattern: #"^[\d/\.\-]+\s+("# + units + #")\.?\s+"#, options: [.caseInsensitive])
    }()

    /// "dark chocolate" for "70% dark chocolate": the number would hide the food from the shelf-life table.
    static func withoutPercentage(_ name: String) -> String {
        name.trimmed.replacingOccurrences(of: leadingPercentage + #"\s*"#, with: "", options: [.regularExpression, .caseInsensitive])
    }

    /// Sentence case as written ("Butter, melted, plus extra") — `.capitalized` Title-Cased every word.
    static func formatForDisplay(_ name: String) -> String {
        let trimmed = name.trimmingCharacters(in: .whitespaces)
        guard let first = trimmed.first else { return trimmed }
        return first.uppercased() + trimmed.dropFirst()
    }

    static func extractMainName(_ name: String) -> String {
        var result = name

        // Strip leading range prefix like "- 1 cup " or "– 1 "
        if let regex = leadingRangeRegex,
           let match = regex.firstMatch(in: result, options: [], range: NSRange(result.startIndex..., in: result)),
           let range = Range(match.range, in: result) {
            result = String(result[range.upperBound...]).trimmingCharacters(in: .whitespaces)
        }

        // Strip leading quantity+unit (handles already-saved strings like "1/4 tsp kosher salt", "1 cup oil")
        var countUnitWord: String?
        if let regex = qtyUnitRegex,
           let match = regex.firstMatch(in: result, options: [], range: NSRange(result.startIndex..., in: result)),
           let range = Range(match.range, in: result) {
            if let unitRange = Range(match.range(at: 1), in: result) {
                let word = String(result[unitRange])
                if UnitConversion.countUnitPlurals[UnitConversion.canonicalUnit(word)] != nil { countUnitWord = word }
            }
            result = String(result[range.upperBound...]).trimmingCharacters(in: .whitespaces)
        }

        // Strip a leading bare quantity/count with no unit ("1 chicken breast" → "chicken breast", "2-3 eggs" → "eggs", "20 cm tortillas" → "tortillas"); the amount has its own column.
        result = result.replacingOccurrences(
            of: "(?i)(?!" + leadingPercentage + ")" + #"^\d+(?:[./]\d+)?(?:\s*[-–—]\s*\d+(?:[./]\d+)?)?\s+(?:[cm]m\s+)?(?=\S)"#,
            with: "",
            options: .regularExpression
        ).trimmingCharacters(in: .whitespaces)

        // A bracket ends the name ("butter (1 stick), softened") once a food stands before it. After the amount alone
        // ("1 can (400g) chopped tomatoes") or descriptors alone ("fresh (or frozen) peas") the food is behind it. A
        // count unit with nothing else ("6 cloves (whole)") is the food itself.
        for _ in 0..<maxBrackets {
            guard let open = result.firstIndex(of: "(") else { break }
            let before = String(result[..<open]).trimmingCharacters(in: .whitespaces)
            guard firstFood(in: before) == nil, let behind = textBehindBracket(in: result, from: open, before: before) else {
                result = before
                break
            }
            result = behind
        }
        if result.isEmpty, let countUnitWord { result = countUnitWord }

        // Strip trailing orphaned closing paren with no matching open paren
        if result.hasSuffix(")") && !result.contains("(") {
            result = String(result.dropLast()).trimmingCharacters(in: .whitespaces)
        }

        // Strip "such as ..." and "like ..." alternative descriptions common in recipe writing
        for phrase in [" such as ", " like a ", " like "] {
            if let range = result.range(of: phrase, options: .caseInsensitive) {
                result = String(result[..<range.lowerBound]).trimmingCharacters(in: .whitespaces)
                break
            }
        }

        // Last, so a food in its own clause or behind a bracket wins ("in oil flaked, tuna", "in water solid (5 oz) tuna").
        return firstFood(in: result) ?? foodBehindPackingNote(in: result) ?? ""
    }

    /// `name` as written, without the clauses at its end that only say how to prepare or use the food ("Salt, for the
    /// marinade" → "Salt"). A clause that names a food or which kind to buy stays, with all before it ("Butter, or ghee").
    static func withoutUseNotes(_ name: String) -> String {
        var clauses = name.components(separatedBy: ",")
        while clauses.count > 1, let last = clauses.last,
              isUseNote(last, on: clauses.dropLast().joined(separator: ",")) { clauses.removeLast() }
        let kept = clauses.joined(separator: ",").trimmed
        // Descriptors alone ("Frozen, chopped") leave no food, so the line stays whole.
        return extractMainName(kept).isEmpty ? name.trimmed : kept
    }

    private static func isUseNote(_ clause: String, on food: String) -> Bool {
        // The comma may be inside a bracket ("kombu (2 pieces, soaked)"), and a bracket may hold an amount or a food.
        guard !clause.contains(where: { "()[]{};:".contains($0) }) else { return false }
        let words = noteClauseWords(clause.split(whereSeparator: \.isWhitespace).joined(separator: " "))
        let rest = words.drop(while: isNoteWord)
        // "yeast, if using instant yeast" names the kind; "salt, if using unsalted butter" doesn't.
        let foodWords = IngredientWordMatcher.words(in: food)
        guard !zip(rest, rest.dropFirst()).contains(where: { buyingWords.contains($0) && foodWords.contains($1) })
        else { return false }
        let leading = words[..<rest.startIndex].flatMap { word in
            [word] + word.split(whereSeparator: { "/&-–".contains($0) }).map(String.init)
        }
        guard buyingWords.isDisjoint(with: leading) else { return false }
        // "wine, dry" is a kind of wine; "chickpeas, patted dry" aren't.
        guard !leading.contains("dry") || leading.contains("patted") else { return false }
        guard !leading.contains(where: { isSold(food, as: $0) }) else { return false }
        if rest.first == "plus" {
            let extra = rest.dropFirst()
            return ["extra", "more"].contains(extra.first ?? "") && isUsePhrase(extra.dropFirst())
        }
        return isUsePhrase(rest)
    }

    /// Whether `food` is another product with `word` after it ("beef, minced", "tomatoes, crushed").
    private static func isSold(_ food: String, as word: String) -> Bool {
        guard let foods = soldAsFoods[word] else { return false }
        let foodWords = IngredientWordMatcher.words(in: food)
        let isMeatCut = word == "minced" || word == "shredded"
        if isMeatCut && DietaryInference.containsMeat(foodWords) { return true }
        return (isMeatCut ? foods + moreMeats : foods).contains {
            IngredientWordMatcher.matches(textWords: foodWords, keyword: $0)
        }
    }

    /// Whether `words` are nothing, or a short phrase that only says how the food is used ("for the marinade", "to serve").
    /// A closed list: a phrase it doesn't know may name another food ("if dairy-free, oat milk") or a kind ("at least 70%").
    private static func isUsePhrase(_ words: ArraySlice<String>) -> Bool {
        guard let opener = words.first else { return true }
        guard !mayNameWhatToBuy(words) else { return false }
        let next = words.dropFirst().first ?? ""
        switch opener {
        case "into": return buyingWords.isDisjoint(with: words)
        case "for": return words.count <= 5 && !words.contains("use")
        case "to": return next == "taste" ? words.count == 2 : words.count <= 4 && !words.contains("use")
        case "as": return ["needed", "required"].contains(next) && words.count == 2
        case "if": return next == "using" || (["needed", "desired"].contains(next) && words.count == 2)
        case "at": return next == "room"
        case "up": return words.count == 1
        default: return false
        }
    }

    /// Whether a use phrase may go on to another food ("for greasing or oil", "for gluten-free tamari") or end in which
    /// kind to buy ("if using instant"). After "and", "or" or "with", prep words and one more use are fine.
    private static func mayNameWhatToBuy(_ phrase: ArraySlice<String>) -> Bool {
        let words = phrase.flatMap { word -> [String] in
            // "1/2-inch" is a size; "serve/naan" offers a choice. A lone "&" or "-" arrives here empty.
            guard !word.contains(where: \.isNumber) else { return [word] }
            let choices = word.split(whereSeparator: { "/&".contains($0) }).map { [String($0)] }
            return choices.isEmpty ? ["or"] : Array(choices.joined(separator: ["or"]))
        }
        if let last = words.last, buyingWords.contains(last) { return true }
        if words.contains(where: { $0.hasSuffix("-free") || dietWords.contains($0) }) { return true }
        return words.indices.contains(where: { index in
            guard secondFoodOpeners.contains(words[index]) else { return false }
            let rest = words[(index + 1)...].drop(while: isNoteWord)
            guard let use = rest.first else { return false }
            return rest.count > 1 || !useVerbs.contains(use)
        })
    }

    /// The first comma can follow a descriptor ("Skinless, boneless chicken thighs"), so the food is the first clause
    /// with a food left once those words go; "Frozen, thawed" has none.
    private static func firstFood(in text: String) -> String? {
        text.components(separatedBy: ",").enumerated()
            .map { (index: $0.offset, text: removeLeadingPrepWords($0.element.trimmingCharacters(in: .whitespaces))) }
            .first { !isNote($0.text, afterComma: $0.index > 0) }?.text
    }

    /// The food behind the first packing note after a comma ("canned, in juice pineapple").
    private static func foodBehindPackingNote(in text: String) -> String? {
        for clause in text.components(separatedBy: ",").dropFirst() {
            if let food = foodInPackingClause(clause) { return food }
        }
        return nil
    }

    /// The food behind "in juice" or "without added salt" ("in juice pineapple"), or nil when the note goes on
    /// ("in water or broth", "in water 400 g") or names something else ("in light coconut milk").
    private static func foodInPackingClause(_ clause: String) -> String? {
        let words = clause.split(whereSeparator: \.isWhitespace).map(String.init).drop { isNoteWord(plainWord($0)) }
        guard let opener = words.first.map(plainWord), opener == "in" || opener == "without" else { return nil }
        var end: Int?
        for index in words.indices.dropFirst() {
            let word = plainWord(words[index])
            if packingWords.contains(word) {
                let next = words[(index + 1)...].first.map(plainWord) ?? ""
                // The first packing word is always the packing: "in water chestnuts" are chestnuts.
                if end != nil, foodsOpeningWithPacking[word]?.contains(next) == true {
                    end = index
                    break
                }
                end = index + 1
            } else if !packingQualifiers.contains(word), !joiners.contains(word) {
                break
            }
        }
        guard let end else { return nil }
        let behind = words[end...]
        guard let next = behind.first.map(plainWord), !next.isEmpty, !joiners.contains(next),
              !packingNoteEndings.contains(next), !behind.contains(where: { $0.contains(where: \.isNumber) }),
              !behind.map(plainWord).allSatisfy({
                  packingQualifiers.contains($0) || packingStates.contains($0) || isNoteWord($0)
              })
        else { return nil }
        let food = removeLeadingPrepWords(behind.joined(separator: " "))
        return isNote(food, afterComma: true) ? nil : food
    }

    /// What's left to read once the bracket at `open` is gone, or nil when it holds the food ("fresh (coriander) leaves").
    private static func textBehindBracket(in text: String, from open: String.Index, before: String) -> String? {
        guard let last = text[open...].lastIndex(of: ")") else { return nil }
        let close = closingBracket(in: text, from: open) ?? last
        let behind = String(text[text.index(after: close)...]).trimmingCharacters(in: .whitespaces)
        if before.isEmpty {
            // "(250g) all-purpose (plain) flour": the food is behind the last bracket when there is one there.
            let tail = String(text[text.index(after: last)...]).trimmingCharacters(in: .whitespaces)
            return firstFood(in: tail) == nil ? behind : tail
        }
        let inside = String(text[text.index(after: open)..<close])
        guard inside.contains(where: \.isNumber) || isNote(inside, afterComma: true) else { return nil }
        // The comma keeps a note behind the bracket a note ("frozen (thawed) for 2 hours").
        return before + ", " + behind
    }

    /// The ")" that closes the bracket at `open`, nested ones skipped.
    private static func closingBracket(in text: String, from open: String.Index) -> String.Index? {
        var depth = 0
        for index in text[open...].indices {
            if text[index] == "(" { depth += 1 }
            if text[index] == ")" { depth -= 1 }
            if depth == 0 { return index }
        }
        return nil
    }

    /// The one comparison key for matching an ingredient against anything (pantry, substitutes, nutrition): the main
    /// name lowercased with whitespace collapsed, so "Fresh Basil" and "basil" compare equal.
    static func matchKey(_ name: String) -> String {
        extractMainName(name)
            .lowercased()
            .split(whereSeparator: \.isWhitespace)
            .joined(separator: " ")
    }

    static func extractPreparationNotes(_ name: String) -> String? {
        let parts = name.split(separator: ",").map { $0.trimmingCharacters(in: .whitespaces) }
        var phrases: [String] = []

        // Comma clauses after the main name are the prep detail ("chicken breast, cut into cubes" → "cut into cubes").
        phrases.append(contentsOf: parts.dropFirst().map { $0.lowercased() })

        // Plus any prep keyword in the descriptor before the first comma ("boneless skinless chicken" → boneless, skinless).
        let head = parts.first ?? name
        for word in head.components(separatedBy: .whitespaces) {
            let clean = word.trimmingCharacters(in: CharacterSet.punctuationCharacters).lowercased()
            if preparationKeywords.contains(clean) { phrases.append(clean) }
        }

        // Dedupe: drop empties, exact repeats, and any phrase already contained in a longer kept one ("cut" ⊂ "cut into cubes").
        var kept: [String] = []
        for phrase in phrases where !phrase.isEmpty {
            if kept.contains(where: { $0.contains(phrase) }) { continue }
            kept.removeAll { phrase.contains($0) }
            kept.append(phrase)
        }

        return kept.isEmpty ? nil : kept.joined(separator: ", ")
    }
    
    /// Whether a clause holds no food: note words alone, joined or not ("well-drained"), or after a comma, note words
    /// and a phrase like "to taste".
    private static func isNote(_ clause: String, afterComma: Bool) -> Bool {
        let rest = noteClauseWords(clause).drop(while: isNoteWord)
        guard let next = rest.first else { return true }
        // "cut up" arrives here as "up", its "cut" already dropped.
        return afterComma && (noteOpeners.contains(next) || rest.elementsEqual(["up"]))
    }

    private static func noteClauseWords(_ clause: String) -> [String] {
        clause.lowercased()
            .replacingOccurrences(of: "bone in", with: "bone-in")
            .replacingOccurrences(of: "skin on", with: "skin-on")
            .components(separatedBy: .whitespaces).map(plainWord)
    }

    /// A note word, or note words alone joined by a symbol ("drained/rinsed", "well-drained").
    private static func isNoteWord(_ word: String) -> Bool {
        word.split(whereSeparator: { "/&".contains($0) }).allSatisfy { part in
            noteWords.contains(String(part))
                || part.split(whereSeparator: { "-–".contains($0) }).allSatisfy { noteWords.contains(String($0)) }
        }
    }

    private static func plainWord(_ word: String) -> String {
        word.trimmingCharacters(in: .punctuationCharacters).lowercased()
    }

    /// Drops the descriptors a name opens with, and whatever joins them ("fresh or dried noodles", "boneless & skinless
    /// chicken", "fresh/frozen peas").
    private static func removeLeadingPrepWords(_ text: String) -> String {
        var words = text.components(separatedBy: .whitespaces)[...]
        repeat {
            words = words.drop { word in
                word.split(whereSeparator: { "/&".contains($0) }).allSatisfy { isDescriptorOrJoiner(String($0)) }
            }
            if let packingEnd = endOfPacking(in: words) {
                words = words[packingEnd...]
            } else if let prepEnd = endOfDescribedPrep(in: words) {
                words = words[prepEnd...]
                // "Finely chopped dried apricots" aren't fresh ones.
                if let kind = words.first.map(plainWord), kind == "dried" || kind == "frozen" { break }
            } else {
                break
            }
        } while !words.isEmpty
        return words.joined(separator: " ")
    }

    /// Where "firmly packed" or "well-packed" ends when `words` open with it. Nil for "lightly salted", and when what
    /// follows would stand for the food: "packed in oil", "packed cup".
    private static func endOfPacking(in words: ArraySlice<String>) -> Int? {
        let parts = words.prefix(while: { word in
            IngredientDescriptors.packing.isSuperset(of: plainWord(word).split(separator: "-").map(String.init))
        })
        guard let last = parts.lastIndex(where: { word in
            IngredientDescriptors.packed.contains { plainWord(word).hasSuffix($0) }
        }) else { return nil }
        let next = words[(last + 1)...].first.map(plainWord) ?? ""
        guard !["in", "with", "down"].contains(next), UnitConversion.unitSynonyms[UnitConversion.canonicalUnit(next)] == nil else { return nil }
        return last + 1
    }

    /// Where "very finely chopped" or "roughly-chopped" ends when `words` open with it. Nil when what follows the "finely" isn't a
    /// descriptor ("finely ground almonds", "lightly salted butter") or makes another product ("finely minced beef").
    private static func endOfDescribedPrep(in words: ArraySlice<String>) -> Int? {
        for index in words.indices {
            let parts = plainWord(words[index]).split(whereSeparator: { "/&-–".contains($0) }).map(String.init)
            let rest = parts.drop(while: IngredientDescriptors.degrees.contains)
            guard index > words.startIndex || rest.count < parts.count else { return nil }
            guard !rest.isEmpty else { continue }
            let food = words[(index + 1)...].joined(separator: " ")
            return rest.allSatisfy { isDescriptorOrJoiner($0) && !isSold(food, as: $0) } ? index + 1 : nil
        }
        return nil
    }

    private static func isDescriptorOrJoiner(_ word: String) -> Bool {
        let plain = plainWord(word)
        return joiners.contains(word) || joiners.contains(plain) || preparationKeywords.contains(plain)
    }
}
