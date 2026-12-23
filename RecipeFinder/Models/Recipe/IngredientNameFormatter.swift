import Foundation

struct IngredientNameFormatter {
    
    private static let preparationKeywords = IngredientDescriptors.preparation.union([
        "cut", "bite-sized", "pieces", "cubed", "julienned",
        "boneless", "skinless", "trimmed", "peeled", "seeded",
        "cooked", "room temperature", "softened", "melted", "beaten"
    ])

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

        // Strip a leading bare quantity/count with no unit ("1 chicken breast" → "chicken breast", "2-3 eggs" → "eggs"); the amount has its own column.
        result = result.replacingOccurrences(
            of: #"^\d+(?:[./]\d+)?(?:\s*[-–—]\s*\d+(?:[./]\d+)?)?\s+(?=\S)"#,
            with: "",
            options: .regularExpression
        ).trimmingCharacters(in: .whitespaces)

        // Strip parenthetical content (handles nested and unclosed parens). A bracket straight after the amount
        // ("1 can (400g) chopped tomatoes") leaves the name after it; a count unit with nothing else ("6 cloves (whole)")
        // is the food itself.
        if let parenStart = result.firstIndex(of: "(") {
            let before = String(result[..<parenStart]).trimmingCharacters(in: .whitespaces)
            if before.isEmpty, let close = result.lastIndex(of: ")") {
                result = String(result[result.index(after: close)...]).trimmingCharacters(in: .whitespaces)
            } else {
                result = before
            }
            if result.isEmpty, let countUnitWord { result = countUnitWord }
        }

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

        // The first comma can follow a descriptor ("Skinless, boneless chicken thighs"), so the food is the first
        // clause with anything left once those words go.
        return result.components(separatedBy: ",")
            .map { removeLeadingPrepWords($0.trimmingCharacters(in: .whitespaces)) }
            .first { !$0.isEmpty } ?? ""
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
    
    private static func removeLeadingPrepWords(_ text: String) -> String {
        var words = text.components(separatedBy: .whitespaces)
        
        while let firstWord = words.first {
            let cleanedWord = firstWord.trimmingCharacters(in: CharacterSet.punctuationCharacters)
            if preparationKeywords.contains(cleanedWord.lowercased()) {
                words.removeFirst()
            } else {
                break
            }
        }
        
        return words.joined(separator: " ")
    }
}
