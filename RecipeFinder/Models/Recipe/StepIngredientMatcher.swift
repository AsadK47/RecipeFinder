import Foundation

/// Which ingredients a cooking step uses, read from the step's words — so cooking mode can show each step's
/// ingredients. Precision over recall: a wrong ingredient on a step misleads the cook more than a missing one.
/// Checked against the 332 bundled recipes (a Python port), not only hand-made lines.
enum StepIngredientMatcher {

    /// One ingredient a step uses. `stepGivesAmount` when the step states its own amount ("1 tbsp oil", "the
    /// remaining oil") — the recipe's total amount would then be wrong for this step.
    struct Use: Equatable {
        let index: Int
        let stepGivesAmount: Bool
    }

    /// Head words too generic to stand for one ingredient ("the sauce" with soy and fish sauce in the recipe).
    private static let genericHeadWords: Set<String> = [
        "powder", "sauce", "paste", "seeds", "seed", "leaves", "leaf", "extract", "juice", "zest", "mix",
        "stock", "cloves", "clove", "flakes", "water", "chunks", "chunk"
    ]
    /// Cut words: "chicken breast" is "the chicken" in a step, "cinnamon stick" is "the cinnamon".
    private static let cutWords: Set<String> = [
        "breast", "breasts", "thigh", "thighs", "fillet", "fillets", "mince", "drumsticks", "wings", "legs", "stick",
        "sticks", "pod", "pods", "bulb", "cube", "cubes", "chunks", "chunk"
    ]
    /// Shapes a food is bought in: "chocolate chips" is "the chocolate" in a step, unless another row is named
    /// that ("melt the chocolate" with "dark chocolate" is the dark), the word isn't a food ("oven chips"), or
    /// what follows makes it something else ("chocolate shavings", "the chocolate mix").
    private static let formWords: Set<String> = ["chips"]
    private static let notFoodWords: Set<String> = ["oven"]
    private static let madeFromWords: Set<String> = [
        "shavings", "curls", "shards", "sprinkles", "mix", "mixture", "batter", "dough", "frosting", "icing",
        "buttercream", "ganache", "glaze", "sauce", "cake", "sponge", "layer", "topping", "drizzle", "coating",
        "brownies", "cookies", "biscuits", "filling", "cream", "mousse"
    ]
    /// A word after a match that makes it a different ingredient: "garlic powder", "pepper flakes", "tomato paste".
    private static let compoundWords: Set<String> = [
        "powder", "sauce", "paste", "flakes", "extract", "juice", "zest", "stock", "seeds", "seed", "oil", "milk",
        "chives", "vinegar", "purée", "puree"
    ]
    /// Words that mean the ingredient isn't used: "without oil", "no salt".
    private static let negations: Set<String> = ["without", "no"]
    /// Words before a match that mean the step sets its own amount ("half the butter", "a few curry leaves").
    private static let partialAmountWords: Set<String> = [
        "half", "remaining", "rest", "more", "extra", "some", "few", "little", "handful", "pinch", "splash",
        "dash"
    ]
    /// Words that set an amount only before "of" ("a third of the oil", "the last of the oil"), since they also
    /// order things ("a third bowl", "add the oil last") or are verbs ("quarter the tomato").
    private static let partialOfWords: Set<String> = [
        "quarter", "quarters", "third", "thirds", "last", "most"
    ]

    /// Note words that say nothing about which of two same-name rows a step means.
    private static let noteStopWords: Set<String> = [
        "for", "the", "a", "an", "to", "and", "or", "of", "plus", "extra", "if", "using", "optional", "more",
        "divided", "heaped", "very", "into", "per", "up", "about", "with", "in", "on", "at", "as", "each", "cut",
        "inch", "piece", "pieces", "large", "small", "medium", "finely", "roughly", "thinly"
    ]
    // A fixed pattern, so it always compiles; nil would only mean no note words are read.
    private static let wordRegex = try? NSRegularExpression(pattern: #"\p{L}+"#, options: [])
    private static let bracketRegex = try? NSRegularExpression(pattern: #"\([^)]*\)?"#, options: [])

    private struct Candidate {
        let words: [String]
        let isFullName: Bool
        let index: Int
        var isForm = false
        /// A one-word stand-in for a longer name ("cups" for "peanut butter cups"), not the whole name.
        var isShortened: Bool { words.count == 1 && !isFullName }
    }

    /// The ingredients the step names, in recipe order, each once.
    static func uses(in step: String, from ingredients: [Ingredient]) -> [Use] {
        let text = step.lowercased()
        guard text.contains(where: \.isLetter) else { return [] }
        let keys = ingredients.map { IngredientNameFormatter.matchKey($0.name).split(separator: " ").map(String.init) }
        // The last word of every ingredient name: "garlic cloves" is garlic, so "cloves" there isn't the spice.
        let nameEnds = Set(keys.compactMap(\.last))
        let allCandidates = keys.enumerated().flatMap { i, key in self.candidates(for: key, index: i) }
        let twinsLeftOut = sameNameRowsLeftOut(in: text, ingredients: ingredients, keys: keys, names: allCandidates)
        // Garnish rows whose purpose ("to serve", "to dust") the step doesn't name may give way below.
        let garnishPurposes = ingredients.indices.reduce(into: [Int: Set<String>]()) { purposes, i in
            let words = garnishPurposeWords(ingredients[i].name)
            if !words.isEmpty { purposes[i] = Set(words.map(stem)) }
        }
        let stepStems: Set<String> = garnishPurposes.isEmpty
            ? [] : freeWordStems(in: text, outside: allCandidates.flatMap { ranges(of: $0.words, in: text) })
        let garnishRows = Set(garnishPurposes.keys)
        let yieldingGarnishes = Set(garnishPurposes.filter { $0.value.isDisjoint(with: stepStems) }.keys)
        let givesWay = { (candidate: Candidate) in yieldingGarnishes.contains(candidate.index) && !candidate.isFullName }
        // A form match ("the chocolate" for "chocolate chips") is a guess: any other row named with that food
        // ("chocolate bar", "dark chocolate"; a garnish giving way aside) may be the one meant, so it wins. Another
        // row's word just before ("the white chocolate" with white and dark chips) points away from this row.
        let formFoods = Dictionary(grouping: allCandidates.filter(\.isForm), by: \.index).mapValues { Set($0.flatMap(\.words)) }
        let formRivalled = { (candidate: Candidate) in
            keys.indices.contains { row in
                keys[row] != keys[candidate.index] && !yieldingGarnishes.contains(row)
                    && keys[row].contains(candidate.words[0]) && formFoods[row]?.contains(candidate.words[0]) != true
            }
        }
        let isOtherRowsWord = { (word: String?, candidate: Candidate) -> Bool in
            guard let word, !noteStopWords.contains(word), !keys[candidate.index].contains(word) else { return false }
            return keys.contains { $0 != keys[candidate.index] && $0.contains(word) }
        }

        // Longest phrase first, full names before partial ones; each tier claims its spans before the next, so
        // "sesame oil" and "spring onions" aren't also read as the plain oil or onion.
        let candidates = allCandidates.filter { !twinsLeftOut.contains($0.index) }
            .sorted { ($0.words.count, $0.isFullName ? 1 : 0) > ($1.words.count, $1.isFullName ? 1 : 0) }
        var claimed: [Range<String.Index>] = []
        var found: [Int: Bool] = [:]
        var tierStart = candidates.startIndex
        while tierStart < candidates.endIndex {
            let tier = (candidates[tierStart].words.count, candidates[tierStart].isFullName)
            let tierEnd = candidates[tierStart...].firstIndex { ($0.words.count, $0.isFullName) != tier }
                ?? candidates.endIndex
            var tierClaims: [Range<String.Index>] = []
            let tierHits = candidates[tierStart..<tierEnd].map { candidate -> (candidate: Candidate, hits: [Range<String.Index>]) in
                // Every mention is claimed, so a second "spring onions" can't be read as the plain onion either.
                (candidate, ranges(of: candidate.words, in: text).filter { range in
                    !claimed.contains { $0.overlaps(range) }
                        && !compoundWords.contains(word(after: range, in: text) ?? "")
                        && !isNegatedOrCompound(range, in: text, phraseLength: candidate.words.count, nameEnds: nameEnds)
                        && !(candidate.isShortened
                            && isMeasure(range, in: text, ownKey: keys[candidate.index], keys: keys))
                })
            }
            // A garnish named only by a shortened form gives way to a cooking row there: in "a quarter of the cream"
            // with "heavy whipping cream" and "whipped cream, to serve", the cook means the cream they cook with. It
            // stays when named in full ("the butter" for "butter, to finish"), when it shares the cooking row's name
            // (same-name rows are decided above) or when the step names its purpose ("Dust with sugar").
            for (candidate, hits) in tierHits where found[candidate.index] == nil {
                let cookingHits = tierHits.filter { other in
                    !garnishRows.contains(other.candidate.index) && keys[other.candidate.index] != keys[candidate.index]
                }.flatMap { $0.hits }
                var kept = givesWay(candidate) ? hits.filter { hit in !cookingHits.contains { $0.overlaps(hit) } } : hits
                if candidate.isForm {
                    kept = formRivalled(candidate) ? [] : kept.filter { hit in
                        !madeFromWords.contains(word(after: hit, in: text) ?? "")
                            && !isOtherRowsWord(wordsBefore(hit, in: text).last, candidate)
                    }
                }
                guard let first = kept.first else { continue }
                found[candidate.index] = stepGivesAmount(before: first, in: text)
                tierClaims += hits
            }
            claimed += tierClaims
            tierStart = tierEnd
        }
        return found.keys.sorted().map { Use(index: $0, stepGivesAmount: found[$0] ?? false) }
    }

    /// Rows sharing a name ("double cream, for the ganache" + "double cream") would both show, with both amounts,
    /// on every step naming it. A step drops a row only on evidence: a purpose word beside every mention ("the
    /// drizzle sugar", "the oil for the rice") picks those rows; else rows whose purpose words the step uses outside
    /// any ingredient name ("To make the ganache…", "Marinate…" for "for the marinade") beat those it doesn't, and
    /// with no such word a lone row without a purpose beats rows set aside "for …" something. Otherwise every row
    /// stays, garnishes ("to serve") included — a guess would show the wrong amount as if it were right.
    private static func sameNameRowsLeftOut(in text: String, ingredients: [Ingredient], keys: [[String]],
                                            names: [Candidate]) -> Set<Int> {
        let groups = Dictionary(grouping: keys.indices.filter { !keys[$0].isEmpty }) { keys[$0] }
            .values.filter { $0.count > 1 }
        guard !groups.isEmpty else { return [] }
        let stepStems = freeWordStems(in: text, outside: names.flatMap { ranges(of: $0.words, in: text) })
        var leftOut: Set<Int> = []
        for group in groups {
            let rows = group.map { index -> (index: Int, score: Int, purposes: [[String]], stems: Set<String>) in
                // Prep notes ("melted") describe the row, not the step it's for, so only purposes are evidence.
                let purposes = noteClauses(ingredients[index].name).filter { ["for", "to"].contains($0.first ?? "") }
                let stems = Set(purposes.joined().filter { $0.count >= 3 && !noteStopWords.contains($0) }.map(stem))
                return (index, stems.intersection(stepStems).count, purposes, stems)
            }
            if let named = rowsNamedBeside(rows.map { (index: $0.index, stems: $0.stems) }, in: text, names: names) {
                leftOut.formUnion(group.filter { !named.contains($0) })
                continue
            }
            let top = rows.map(\.score).max() ?? 0
            if top > 0 {
                leftOut.formUnion(rows.filter { $0.score < top }.map(\.index))
                continue
            }
            let plain = rows.filter { $0.purposes.isEmpty }
            let garnish = rows.contains { row in row.purposes.contains { $0.first == "to" } }
            if plain.count == 1, !garnish {
                leftOut.formUnion(rows.filter { !$0.purposes.isEmpty }.map(\.index))
            }
        }
        return leftOut
    }

    /// The rows a purpose word right beside each mention picks ("the cake sugar" and "the drizzle sugar" in one
    /// step pick both), or nil when some mention has none — then the whole step is the evidence. A mention inside
    /// brackets, inside another row's longer name ("dark soy sauce") or inside a purpose ("for the egg wash") isn't one.
    private static func rowsNamedBeside(_ rows: [(index: Int, stems: Set<String>)], in text: String,
                                        names: [Candidate]) -> Set<Int>? {
        let group = Set(rows.map(\.index))
        let own = names.filter { group.contains($0.index) }.flatMap { ranges(of: $0.words, in: text) }
        let others = names.filter { !group.contains($0.index) }.flatMap { ranges(of: $0.words, in: text) }
        let whole = NSRange(text.startIndex..., in: text)
        let brackets = (bracketRegex?.matches(in: text, range: whole) ?? []).compactMap { Range($0.range, in: text) }
        let length = { (range: Range<String.Index>) in text.distance(from: range.lowerBound, to: range.upperBound) }
        let mentions = own.filter { mention in
            !own.contains { $0 != mention && $0.lowerBound <= mention.lowerBound && mention.upperBound <= $0.upperBound }
                && !others.contains { $0.overlaps(mention) && length($0) > length(mention) }
                && !brackets.contains { $0.overlaps(mention) }
                && wordsBefore(mention, in: text).reversed().first { !["the", "a", "an"].contains($0) } != "for"
        }
        guard !mentions.isEmpty else { return nil }
        var named: Set<Int> = []
        for mention in mentions {
            guard let beside = besideStems(mention, in: text) else { return nil }
            let scores = rows.map { (index: $0.index, score: $0.stems.intersection(beside).count) }
            guard let top = scores.map(\.score).max(), top > 0 else { return nil }
            named.formUnion(scores.filter { $0.score == top }.map(\.index))
        }
        return named
    }

    /// Stems of up to two words just before a mention ("the red-sauce salt") and of what a "for" right after it names
    /// ("the oil for the rice"); nil when they name two purposes ("the salt for the marinade and batter"). A sentence's
    /// opening verb isn't a purpose ("Drizzle olive oil into the pan" isn't the oil "to drizzle").
    private static func besideStems(_ range: Range<String.Index>, in text: String) -> Set<String>? {
        let joiners: Set<String> = ["and", "or"]
        let sentence = text[..<range.lowerBound].split(omittingEmptySubsequences: false) { ".;:!?".contains($0) }.last ?? ""
        let sentenceLength = sentence.split(whereSeparator: \.isWhitespace).count
        let before = wordsBefore(range, in: text)
        var words: [String] = []
        for (offset, token) in before.enumerated().reversed() {
            let parts = token.split { !$0.isLetter }.map(String.init)
            guard let last = parts.last, !noteStopWords.contains(last),
                  sentenceLength - (before.count - offset) > 0 else {
                if !words.isEmpty, joiners.contains(token) { return nil }
                break
            }
            words += parts
            if words.count >= 2 { break }
        }
        let after = text[range.upperBound...].prefix { !",.;:()".contains($0) }.split { !$0.isLetter }.map(String.init)
        if after.first == "for" {
            let purpose = after.dropFirst().drop { ["the", "a", "an"].contains($0) }
            let named = purpose.prefix(2).prefix { !noteStopWords.contains($0) }
            if let next = purpose.dropFirst(named.count).first, !named.isEmpty, joiners.contains(next) { return nil }
            words += named
        }
        return Set(words.map(stem))
    }

    /// Verbs of a row set aside to finish a dish ("to serve", "to dust"), not cooked in ("to taste", "to fry").
    private static let garnishVerbs: Set<String> = [
        "serve", "garnish", "finish", "decorate", "dust", "top", "drizzle", "sprinkle", "scatter"
    ]

    /// The garnish verbs of a row's "to …" notes: "icing sugar, to dust" → ["dust"]; "oil, to fry" → [].
    private static func garnishPurposeWords(_ name: String) -> [String] {
        noteClauses(name).compactMap { clause in
            clause.count > 1 && clause[0] == "to" && garnishVerbs.contains(clause[1]) ? clause[1] : nil
        }
    }

    /// The comma clauses after an ingredient's name, as lowercase words: "double cream, for the ganache" →
    /// [["for", "the", "ganache"]]. Brackets are dropped ("salt (0.75 tsp if using unsalted butter)" has none).
    private static func noteClauses(_ name: String) -> [[String]] {
        let unbracketed = name.lowercased().replacingOccurrences(of: #"\([^)]*\)?"#, with: "", options: .regularExpression)
        return unbracketed.split(separator: ",").dropFirst()
            .map { clause in clause.split { !$0.isLetter }.map(String.init) }
            .filter { !$0.isEmpty }
    }

    /// Stems of the step's words that aren't part of an ingredient's name ("sauce" in "soy sauce" names no purpose)
    /// or in brackets ("the fine sugar (not the meringue sugar)").
    private static func freeWordStems(in text: String, outside names: [Range<String.Index>]) -> Set<String> {
        guard let regex = wordRegex else { return [] }
        let whole = NSRange(text.startIndex..., in: text)
        let brackets = (bracketRegex?.matches(in: text, range: whole) ?? []).compactMap { Range($0.range, in: text) }
        let spans = names + brackets
        let words = regex.matches(in: text, range: NSRange(text.startIndex..., in: text))
            .compactMap { Range($0.range, in: text) }
            .filter { word in !spans.contains { $0.overlaps(word) } }
        return Set(words.map { stem(String(text[$0])) })
    }

    /// "glazing"/"glaze", "marinate"/"marinade", "yolks"/"yolk" share a stem; "saucepan" and "sauce" don't.
    private static func stem(_ word: String) -> String {
        var stem = word
        for suffix in ["ing", "ed", "es", "s"] where stem.hasSuffix(suffix) && stem.count > suffix.count + 2 {
            stem = String(stem.dropLast(suffix.count))
            break
        }
        if stem.hasSuffix("e"), stem.count > 3 { stem = String(stem.dropLast()) }
        return String(stem.prefix(6))
    }

    /// Phrases that may stand for an ingredient: its full name (each side of an "or"), its last two words
    /// ("light soy sauce" → "soy sauce"), its head word ("red onion" → "onion") unless that's generic, and the
    /// word before a cut or form ("chicken breast" → "chicken", "chocolate chips" → "chocolate").
    private static func candidates(for key: [String], index: Int) -> [Candidate] {
        // "tuna in spring water" is the tuna: what follows "in" is what it's packed in, not the ingredient.
        if let split = key.firstIndex(of: "in"), split > 0, split < key.count - 1 {
            return [Candidate(words: key, isFullName: true, index: index)]
                + candidates(for: Array(key[..<split]), index: index)
        }
        var alternatives = key.split(separator: "or").map(Array.init)
        // "white or rice vinegar" means white vinegar, not anything "white". A borrowed head makes no form match:
        // "milk or dark chocolate chips" has no "milk chips".
        var padded: Set<Int> = []
        if let last = alternatives.last, let head = last.last, alternatives.count > 1 {
            for i in alternatives.indices.dropLast() where alternatives[i].count < last.count {
                alternatives[i].append(head)
                padded.insert(i)
            }
        }
        return alternatives.enumerated().flatMap { offset, words -> [Candidate] in
            guard words.contains(where: { $0.contains(where: \.isLetter) }) else { return [] }
            var list = [Candidate(words: words, isFullName: true, index: index)]
            if words.count >= 3 { list.append(Candidate(words: Array(words.suffix(2)), isFullName: false, index: index)) }
            if words.count >= 2, let head = words.last, head.count >= 3, !genericHeadWords.contains(head) {
                list.append(Candidate(words: [head], isFullName: false, index: index))
            }
            if words.count >= 2, let head = words.last, words[words.count - 2].count >= 3 {
                let food = words[words.count - 2]
                if cutWords.contains(head) {
                    list.append(Candidate(words: [food], isFullName: false, index: index))
                } else if formWords.contains(head), !padded.contains(offset), !notFoodWords.contains(food),
                          !noteStopWords.contains(food) {
                    list.append(Candidate(words: [food], isFullName: false, index: index, isForm: true))
                }
            }
            return list
        }
    }

    /// "without oil" / "no salt", or a one-word match that ends another ingredient's name ("garlic cloves").
    private static func isNegatedOrCompound(_ range: Range<String.Index>, in text: String, phraseLength: Int,
                                            nameEnds: Set<String>) -> Bool {
        guard let previous = wordsBefore(range, in: text).last else { return false }
        return negations.contains(previous) || (phraseLength == 1 && nameEnds.contains(previous))
    }

    /// Words that state an amount before a unit ("a cup of milk"), besides numerals (`isNumber` is also true for
    /// every fraction glyph, "½" to "⅚").
    private static let amountWords: Set<String> = ["a", "an", "one", "two", "three", "four", "five", "six", "half"]

    /// A unit after an amount measures the food named next when that food is another row or something made
    /// ("1 cup frosting", "2 cups of the milk"), so it isn't "peanut butter cups"; "4 slices bacon" (its own row)
    /// and "add 2 sticks then simmer" still mean the bacon slices and cinnamon sticks.
    private static func isMeasure(_ range: Range<String.Index>, in text: String, ownKey: [String],
                                  keys: [[String]]) -> Bool {
        guard UnitConversion.unitSynonyms[String(text[range])] != nil,
              let amount = wordsBefore(range, in: text).last,
              amountWords.contains(amount) || amount.contains(where: \.isNumber)
        else { return false }
        let clause = text[range.upperBound...].prefix(while: { !",.;:()".contains($0) })
        let next = clause.split { !$0.isLetter }.map(String.init).drop(while: { ["of", "the"].contains($0) })
        guard let food = next.first, !ownKey.contains(food) else { return false }
        return madeFromWords.contains(food) || keys.contains { $0 != ownKey && $0.contains(food) }
    }

    /// Only words since the last "and"/"or"/"then" count: in "2 eggs and the butter" the 2 is the eggs'.
    private static func stepGivesAmount(before range: Range<String.Index>, in text: String) -> Bool {
        let words = wordsBefore(range, in: text)
        let own = words.lastIndex { ["and", "or", "then"].contains($0) }.map { words[($0 + 1)...] } ?? words[...]
        let clause = Array(own)
        return clause.indices.contains { i in
            let word = clause[i]
            // "three-quarters" and "two-thirds" are read by their last part.
            let part = word.split(separator: "-").last.map(String.init) ?? word
            let beforeOf = i + 1 < clause.count && clause[i + 1] == "of"
            return partialAmountWords.contains(word) || (beforeOf && partialOfWords.contains(part))
                || word.contains(where: \.isNumber)
        }
    }

    /// Up to four words before the match, within its clause (stops at , . ; : and brackets).
    private static func wordsBefore(_ range: Range<String.Index>, in text: String) -> [String] {
        let clause = text[..<range.lowerBound].split(omittingEmptySubsequences: false) { ",.;:()".contains($0) }.last
        return (clause ?? "").split(whereSeparator: \.isWhitespace).suffix(4).map(String.init)
    }

    private static func word(after range: Range<String.Index>, in text: String) -> String? {
        let rest = text[range.upperBound...]
        guard rest.first?.isWhitespace == true else { return nil }
        let word = rest.drop(while: \.isWhitespace).prefix(while: \.isLetter)
        return word.isEmpty ? nil : String(word)
    }

    /// Whole-word ranges where the phrase appears, its last word in singular or plural form.
    private static func ranges(of phrase: [String], in text: String) -> [Range<String.Index>] {
        guard let last = phrase.last else { return [] }
        let leading = phrase.dropLast().map(NSRegularExpression.escapedPattern(for:))
        let pattern = #"\b"# + (leading + ["(?:" + pluralPattern(last) + ")"]).joined(separator: #"\s+"#) + #"\b"#
        // Every word is escaped, so the pattern always compiles; nil would only mean no match.
        guard let regex = try? NSRegularExpression(pattern: pattern, options: [.caseInsensitive]) else { return [] }
        return regex.matches(in: text, range: NSRange(text.startIndex..., in: text))
            .compactMap { Range($0.range, in: text) }
    }

    /// "egg"/"eggs" → `egg(?:s|es)?`, "tomatoes"/"peaches" → `tomato…`/`peach(?:s|es)?`, "berry"/"berries" →
    /// `berr(?:y|ies)`, "chilli"/"chillies" match each other.
    private static func pluralPattern(_ word: String) -> String {
        let vowels: Set<Character> = ["a", "e", "i", "o", "u"]
        let escaped = NSRegularExpression.escapedPattern(for:)
        if word.hasSuffix("ies"), word.count > 4 { return escaped(String(word.dropLast(3))) + "(?:y|ies|i|is)" }
        if word.hasSuffix("y"), word.count > 2, let before = word.dropLast().last, !vowels.contains(before) {
            return escaped(String(word.dropLast())) + "(?:y|ies)"
        }
        if word.hasSuffix("i"), word.count > 3 { return escaped(word) + "(?:s|es)?|" + escaped(String(word.dropLast())) + "ies" }
        var stem = word
        if ["oes", "ches", "shes", "xes", "sses"].contains(where: { word.hasSuffix($0) }), word.count > 4 {
            stem = String(word.dropLast(2))
        } else if word.hasSuffix("s"), !word.hasSuffix("ss"), word.count > 3 {
            stem = String(word.dropLast())
        }
        return escaped(stem) + "(?:s|es)?"
    }
}

extension CookingPlan {
    /// For each item, the ingredients it uses (none for the ingredient list). Compute once per cook.
    func ingredientUses(from ingredients: [Ingredient]) -> [[StepIngredientMatcher.Use]] {
        items.map { item in
            item.isIngredientList ? [] : StepIngredientMatcher.uses(in: item.displayText, from: ingredients)
        }
    }
}
