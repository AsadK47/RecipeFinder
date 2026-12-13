import Foundation

/// The dislikes most cooks name, offered as one-tap chips in Food preferences (owner #29). Each one also skips the
/// other names a recipe uses for it ("cilantro", "eggplant", "green chillies") and leaves out the near-misses that
/// aren't it ("olive oil" isn't olives, "ground coriander" isn't the leaf), so a chip means what it says.
enum CommonDislike: String, CaseIterable, Sendable, Identifiable {
    case mushrooms, coriander, olives, blueCheese, anchovies, aubergine, spicy

    var id: String { rawValue }

    /// The chip's word, also what's saved in `FoodPreferences.dislikes`.
    var title: String {
        switch self {
        case .mushrooms: "Mushrooms"
        case .coriander: "Coriander"
        case .olives: "Olives"
        case .blueCheese: "Blue cheese"
        case .anchovies: "Anchovies"
        case .aubergine: "Aubergine"
        case .spicy: "Spicy"
        }
    }

    /// Other names a recipe uses for it. Plurals fold on their own (`IngredientWordMatcher`).
    var alsoNamed: [String] {
        switch self {
        case .mushrooms: ["porcini", "shiitake", "chanterelle", "morel", "enoki", "portobello", "portabella"]
        case .coriander: ["cilantro"]
        case .olives: ["kalamata", "tapenade"]
        case .blueCheese: ["stilton", "gorgonzola", "roquefort", "dolcelatte", "danish blue", "cambozola"]
        case .anchovies: ["anchovy"]
        case .aubergine: ["eggplant", "brinjal", "baingan"]
        case .spicy:
            TasteFingerprint.spicyIngredients + ["sichuan peppercorn", "szechuan peppercorn", "crushed red pepper"]
        }
    }

    /// Phrases that name something else, so they don't count ("olive oil" in a salad dressing).
    var notThis: [String] {
        switch self {
        case .olives: ["olive oil"]
        case .coriander: ["ground coriander", "coriander seed", "coriander powder"]
        case .spicy: ["sweet chilli", "sweet chili", "mild chilli", "mild chili", "kashmiri chilli", "kashmiri chili"]
        case .mushrooms, .blueCheese, .anchovies, .aubergine: []
        }
    }

    /// Words that leave a whole line in ("chilli flakes, optional"), matched anywhere in the line as the taste profile
    /// does, so the Spicy chip and `TasteFingerprint` agree on what brings heat.
    var skipsLinesWith: [String] {
        switch self {
        case .spicy: TasteFingerprint.notHotLineWords
        case .mushrooms, .coriander, .olives, .blueCheese, .anchovies, .aubergine: []
        }
    }

    /// One recipe line (an ingredient or the title) read once for every dislike: lowercased, and split into
    /// comma-separated clauses of singular words ("Chillies" → "chilli"), so no comparison folds a plural again.
    struct Line: Sendable {
        let text: String
        let clauses: [[String]]
        /// Every word in any clause, so a rule whose words aren't there skips the clause-by-clause check.
        let words: Set<String>

        init(_ text: String) {
            self.text = text.lowercased()
            clauses = CommonDislike.clauses(of: text).map(CommonDislike.singulars)
            words = Set(clauses.joined())
        }
    }

    // Memoized: every feed rebuild reads the same lines against the same dislikes (`MemoCache`, as the allergens).
    private static let lineCache = MemoCache<String, Line>(maxSize: 8000)
    private static let ruleCache = MemoCache<String, Rule>(maxSize: 64)

    /// `Line(text)`, read once per distinct line.
    static func line(_ text: String) -> Line {
        lineCache.value(for: text, compute: Line.init)
    }

    /// `Rule(dislike)`, built once per distinct dislike.
    static func rule(for dislike: String) -> Rule {
        ruleCache.value(for: dislike, compute: Rule.init)
    }

    /// One dislike read once per recipe (feed rebuilds test it against every line): its words and, for a chip, its
    /// other names, near-misses and skip words, all as singular words.
    struct Rule: Sendable {
        let keywords: [[String]]
        let notThis: [[String]]
        let skipsLinesWith: [String]

        init(_ dislike: String) {
            let common = CommonDislike(dislike: dislike)
            let tokens = common.flatMap { CommonDislike.tokens[$0] }
            keywords = ([CommonDislike.singulars(IngredientWordMatcher.words(in: dislike))] + (tokens?.alsoNamed ?? []))
                .filter { !$0.isEmpty }
            notThis = tokens?.notThis ?? []
            skipsLinesWith = common?.skipsLinesWith ?? []
        }

        /// Whether `line` names it; a chip's skip words leave the whole line in.
        func matches(_ line: Line) -> Bool {
            // Most lines hold none of its words: no clause can match, so skip the substring and run checks.
            guard keywords.contains(where: { $0.first.map(line.words.contains) ?? false }) else { return false }
            if skipsLinesWith.contains(where: { line.text.contains($0) }) { return false }
            return line.clauses.contains(where: matches(singularWords:))
        }

        /// Whether one clause (singular words) names it, once its near-misses are taken out.
        func matches(singularWords: [String]) -> Bool {
            let words = CommonDislike.removing(notThis, from: singularWords)
            return keywords.contains { CommonDislike.containsRun($0, in: words) }
        }
    }

    /// Whether `line` names `dislike`.
    static func matches(dislike: String, line: Line) -> Bool {
        rule(for: dislike).matches(line)
    }

    /// The chip a typed dislike is, any case or plural ("mushroom", "BLUE CHEESE"); nil for anything else.
    init?(dislike: String) {
        let words = Self.singulars(IngredientWordMatcher.words(in: dislike))
        guard let match = Self.allCases.first(where: { Self.tokens[$0]?.title == words }) else { return nil }
        self = match
    }

    /// Whether one clause's words (as `IngredientWordMatcher.words` gives them) name `dislike`: the word itself, or
    /// for a chip, any of its other names — after its near-misses are taken out.
    static func matches(dislike: String, textWords: [String]) -> Bool {
        rule(for: dislike).matches(singularWords: singulars(textWords))
    }

    /// A line's words, one list per comma-separated clause, so a near-miss never spans a comma ("black olives,
    /// oil-cured" isn't "olive oil").
    static func clauses(of text: String) -> [[String]] {
        text.split(whereSeparator: { ",;/()&+".contains($0) })
            .map { IngredientWordMatcher.words(in: String($0)) }
            .filter { !$0.isEmpty }
    }

    /// `textWords` with every run of a phrase replaced by a gap, so words either side don't join into a new match.
    static func removing(_ phrases: [String], from textWords: [String]) -> [String] {
        removing(phrases.map { singulars(IngredientWordMatcher.words(in: $0)) }, from: singulars(textWords))
    }

    private static func removing(_ phrases: [[String]], from words: [String]) -> [String] {
        guard !phrases.isEmpty else { return words }
        var result: [String] = []
        var index = 0
        while index < words.count {
            if let hit = phrases.first(where: { runStarts($0, at: index, in: words) }) {
                result.append("")
                index += hit.count
            } else {
                result.append(words[index])
                index += 1
            }
        }
        return result
    }

    /// Whether `phrase` appears in `words` as a run of whole words (both already singular).
    private static func containsRun(_ phrase: [String], in words: [String]) -> Bool {
        guard !phrase.isEmpty, phrase.count <= words.count else { return false }
        return (0...(words.count - phrase.count)).contains { runStarts(phrase, at: $0, in: words) }
    }

    private static func runStarts(_ phrase: [String], at index: Int, in words: [String]) -> Bool {
        guard !phrase.isEmpty, index + phrase.count <= words.count else { return false }
        return phrase.indices.allSatisfy { words[index + $0] == phrase[$0] }
    }

    /// Each word folded to its singular, the same folding `IngredientWordMatcher` compares by.
    private static func singulars(_ words: [String]) -> [String] {
        words.map(EnglishPlural.singular)
    }

    /// Every chip's words tokenised and folded once.
    private struct Tokens: Sendable {
        let title: [String]
        let alsoNamed: [[String]]
        let notThis: [[String]]
    }

    private static let tokens: [CommonDislike: Tokens] = Dictionary(uniqueKeysWithValues: allCases.map { common in
        let fold = { (text: String) in CommonDislike.singulars(IngredientWordMatcher.words(in: text)) }
        return (common, Tokens(
            title: fold(common.title),
            alsoNamed: common.alsoNamed.map(fold).filter { !$0.isEmpty },
            notThis: common.notThis.map(fold).filter { !$0.isEmpty }
        ))
    })
}

extension FoodPreferences {
    /// Whether this chip is among the dislikes (typed or tapped, any case).
    func dislikes(_ common: CommonDislike) -> Bool {
        cleanDislikes.contains { CommonDislike(dislike: $0) == common }
    }

    /// Typed dislikes that aren't one of the chips, so the chips don't show twice.
    var otherDislikes: [String] {
        cleanDislikes.filter { CommonDislike(dislike: $0) == nil }
    }

    /// Adds the chip's word, or removes every spelling of it if it's there.
    mutating func toggleDislike(_ common: CommonDislike) {
        if dislikes(common) {
            dislikes.removeAll { CommonDislike(dislike: $0) == common }
        } else {
            dislikes.append(common.title)
        }
    }
}
