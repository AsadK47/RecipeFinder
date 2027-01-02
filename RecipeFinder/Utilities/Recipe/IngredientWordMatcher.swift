import Foundation

/// Word-boundary-aware ingredient/keyword matching to kill the `String.contains` bug class ("ham" in "graham", "gin" in "ginger"); supports contiguous multi-word keywords and English plurals (`EnglishPlural`). Does NOT resolve semantic collisions like "sugar" in "sugar snap peas".
enum IngredientWordMatcher {

    /// A keyword's words, and each one's singular. Filing one food asks about hundreds of keywords, so they're split once.
    private static let keywordWordsCache = MemoCache<String, [KeywordWord]>(maxSize: 5_000)

    private struct KeywordWord {
        let word: String
        let singular: String
    }

    /// Whether `text` contains `keyword` as a run of whole words.
    static func matches(text: String, keyword: String) -> Bool {
        matches(textWords: words(in: text), keyword: keyword)
    }

    /// Hot-path overload: tokenise `text` once, test many keywords against it (e.g. `CategoryClassifier.categorize`).
    static func matches(textWords: [String], keyword: String) -> Bool {
        let keywordWords = keywordWordsCache.value(for: keyword) { keyword in
            words(in: keyword).map { KeywordWord(word: $0, singular: EnglishPlural.singular($0)) }
        }
        guard !keywordWords.isEmpty, keywordWords.count <= textWords.count else {
            return false
        }

        // Slide the keyword's word-sequence across the text's words.
        let window = keywordWords.count
        for start in 0...(textWords.count - window) {
            let matched = (0..<window).allSatisfy { offset in
                wordsEqual(textWords[start + offset], keywordWords[offset])
            }
            if matched { return true }
        }
        return false
    }

    /// Lowercased words split on non-alphanumeric boundaries; public so callers can tokenise once and reuse.
    static func words(in term: String) -> [String] {
        term.lowercased()
            .split { !$0.isLetter && !$0.isNumber }
            .map(String.init)
    }

    /// Two words are equal when their singulars are ("blueberries" / "blueberry", "bay leaves" / "bay leaf").
    private static func wordsEqual(_ a: String, _ b: KeywordWord) -> Bool {
        // Every plural shares its singular's first letter: skip the folding for the many pairs that can't match.
        a == b.word || (a.first == b.word.first && EnglishPlural.singular(a) == b.singular)
    }
}
