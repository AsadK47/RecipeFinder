import Foundation

struct IngredientAutocompleteSuggestion: Identifiable, Hashable {
    let name: String
    let category: String
    let source: String
    let score: Int

    var id: String { name.lowercased() }
}

enum IngredientAutocompleteEngine {

    /// A name with its matching forms worked out once.
    private struct Candidate: Sendable {
        let name: String
        let lower: String
        let normalized: String

        init(_ name: String) {
            self.name = name
            lower = name.lowercased()
            normalized = IngredientAutocompleteEngine.normalizeForMatching(name)
        }
    }

    /// The food catalog's matching forms, built once: normalising ~670 names per keystroke thrashed
    /// `IngredientNormalizer`'s 200-entry cache, so each search redid every name (Groceries search took seconds).
    private static let catalog: [Candidate] = uniqueCandidates(FoodsList.getAllFoods()).map(Candidate.init)
    private static let catalogKeys: Set<String> = Set(catalog.map { $0.name.trimmed.lowercased() })

    static func suggestions(for query: String, limit: Int = 6, additionalCandidates: [String] = []) -> [IngredientAutocompleteSuggestion] {
        let trimmedQuery = query.trimmed
        guard !trimmedQuery.isEmpty else { return [] }

        let normalizedQuery = normalizeForMatching(trimmedQuery)
        let queryTokens = tokenize(normalizedQuery)

        // Catalog first, then extra names it doesn't already hold (same order and de-duplication as before).
        var seen = catalogKeys
        var candidatePool = catalog
        for extra in additionalCandidates {
            let key = extra.trimmed.lowercased()
            guard !key.isEmpty, seen.insert(key).inserted else { continue }
            candidatePool.append(Candidate(extra))
        }

        let ranked = candidatePool.compactMap { candidate -> IngredientAutocompleteSuggestion? in
            let score = score(candidate: candidate, query: trimmedQuery, normalizedQuery: normalizedQuery, queryTokens: queryTokens)
            guard score > 0 else { return nil }

            return IngredientAutocompleteSuggestion(
                name: candidate.name,
                category: category(for: candidate.name),
                source: catalogKeys.contains(candidate.lower) ? "Catalog" : "Custom",
                score: score
            )
        }
        .sorted {
            if $0.score == $1.score {
                if $0.name.count == $1.name.count {
                    return $0.name.localizedCaseInsensitiveCompare($1.name) == .orderedAscending
                }
                return $0.name.count < $1.name.count
            }
            return $0.score > $1.score
        }

        return Array(ranked.prefix(limit))
    }

    static func rankedNames(for query: String, limit: Int = 6, additionalCandidates: [String] = []) -> [String] {
        suggestions(for: query, limit: limit, additionalCandidates: additionalCandidates).map { $0.name }
    }

    private static func score(candidate: Candidate, query: String, normalizedQuery: String, queryTokens: [String]) -> Int {
        let lowerCandidate = candidate.lower
        let normalizedCandidate = candidate.normalized
        let lowerQuery = query.lowercased()

        if lowerCandidate == lowerQuery || normalizedCandidate == normalizedQuery {
            return 1000
        }

        if lowerCandidate.hasPrefix(lowerQuery) {
            return 950
        }

        if normalizedCandidate.hasPrefix(normalizedQuery) {
            return 920
        }

        if queryTokens.count > 1, queryTokens.allSatisfy({ token in
            normalizedCandidate.contains(token) || lowerCandidate.contains(token)
        }) {
            return 800
        }

        if lowerCandidate.contains(lowerQuery) {
            return 700
        }

        if normalizedCandidate.contains(normalizedQuery) {
            return 680
        }

        if queryTokens.contains(where: { token in
            lowerCandidate.hasPrefix(token) || normalizedCandidate.hasPrefix(token)
        }) {
            return 640
        }

        return 0
    }

    private static func category(for candidate: String) -> String {
        // Catalog browse-group names are mapped onto the classifier's, so a suggestion files where `categorize` would.
        if let foodCategory = FoodsList.getCategoryForFood(candidate) {
            return CategoryClassifier.normalizedCategory(foodCategory, for: candidate)
        }

        let suggested = CategoryClassifier.suggestCategory(for: candidate)
        return suggested.isEmpty ? "Other" : suggested
    }

    fileprivate static func normalizeForMatching(_ string: String) -> String {
        IngredientNormalizer.normalize(string)
            .trimmed
            .lowercased()
    }

    private static func tokenize(_ string: String) -> [String] {
        string
            .split(whereSeparator: { !$0.isLetter && !$0.isNumber })
            .map { String($0) }
            .filter { !$0.isEmpty }
    }

    private static func uniqueCandidates(_ candidates: [String]) -> [String] {
        var seen = Set<String>()
        var ordered: [String] = []

        for candidate in candidates {
            let key = candidate.trimmed.lowercased()
            guard !key.isEmpty, !seen.contains(key) else { continue }
            seen.insert(key)
            ordered.append(candidate)
        }

        return ordered
    }
}