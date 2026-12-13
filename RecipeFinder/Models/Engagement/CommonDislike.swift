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
    /// comma-separated clauses of words.
    struct Line: Sendable {
        let text: String
        let clauses: [[String]]

        init(_ text: String) {
            self.text = text.lowercased()
            clauses = CommonDislike.clauses(of: text)
        }
    }

    /// Whether `line` names `dislike` — a chip's skip words leave the whole line in.
    static func matches(dislike: String, line: Line) -> Bool {
        if let common = CommonDislike(dislike: dislike), common.skipsLinesWith.contains(where: { line.text.contains($0) }) {
            return false
        }
        return line.clauses.contains { matches(dislike: dislike, textWords: $0) }
    }

    /// The chip a typed dislike is, any case or plural ("mushroom", "BLUE CHEESE"); nil for anything else.
    init?(dislike: String) {
        let words = IngredientWordMatcher.words(in: dislike)
        guard let match = Self.allCases.first(where: { common in
            let titleWords = Self.tokens[common]?.title ?? []
            return titleWords.count == words.count
                && IngredientWordMatcher.matches(textWords: words, keywordWords: titleWords)
        }) else { return nil }
        self = match
    }

    /// Whether a recipe's text (one tokenised line or title) names `dislike`: the word itself, or for a chip, any of
    /// its other names — after its near-misses are taken out.
    static func matches(dislike: String, textWords: [String]) -> Bool {
        guard let common = CommonDislike(dislike: dislike), let tokens = tokens[common] else {
            return IngredientWordMatcher.matches(textWords: textWords, keyword: dislike)
        }
        let words = removing(tokens.notThis, from: textWords)
        return IngredientWordMatcher.matches(textWords: words, keyword: dislike)
            || tokens.alsoNamed.contains { IngredientWordMatcher.matches(textWords: words, keywordWords: $0) }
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
        removing(phrases.map(IngredientWordMatcher.words(in:)), from: textWords)
    }

    private static func removing(_ phraseWords: [[String]], from textWords: [String]) -> [String] {
        let phrases = phraseWords.filter { !$0.isEmpty }
        guard !phrases.isEmpty else { return textWords }
        var result: [String] = []
        var index = 0
        while index < textWords.count {
            let hit = phrases.first { phrase in
                index + phrase.count <= textWords.count
                    && IngredientWordMatcher.matches(
                        textWords: Array(textWords[index..<index + phrase.count]), keywordWords: phrase
                    )
            }
            if let hit {
                result.append("")
                index += hit.count
            } else {
                result.append(textWords[index])
                index += 1
            }
        }
        return result
    }

    /// Every chip's words tokenised once: the feed tests them against each line of every recipe on each rebuild.
    private struct Tokens: Sendable {
        let title: [String]
        let alsoNamed: [[String]]
        let notThis: [[String]]
    }

    private static let tokens: [CommonDislike: Tokens] = Dictionary(uniqueKeysWithValues: allCases.map { common in
        (common, Tokens(
            title: IngredientWordMatcher.words(in: common.title),
            alsoNamed: common.alsoNamed.map(IngredientWordMatcher.words(in:)),
            notThis: common.notThis.map(IngredientWordMatcher.words(in:))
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
