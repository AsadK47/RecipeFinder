import Foundation

/// "1 or 2 onions", "100-150g flour", "1 cup to 2 cups milk": an amount written as a range is read as its largest, so there's enough to buy.
enum AmountRange {
    /// `line` without the lower end of a range it opens with: "1-1½ cups milk" → "1 1/2 cups milk".
    static func takingLargest(opening line: String) -> String {
        guard let match = openingRegex?.firstMatch(in: line, range: NSRange(line.startIndex..., in: line)) else { return line }
        return takingLargest(match, in: line)
    }

    /// `line` without the lower end of its first measured range, when that stands no later than `location`: "flour 100-150g" → "flour 150g".
    static func takingLargest(measured line: String, by location: Int) -> String {
        guard let match = measuredRegex?.firstMatch(in: line, range: NSRange(line.startIndex..., in: line)),
              match.range.location <= location else { return line }
        return takingLargest(match, in: line)
    }

    private static func takingLargest(_ match: NSTextCheckingResult, in line: String) -> String {
        func group(_ index: Int) -> String? { Range(match.range(at: index), in: line).map { String(line[$0]) } }
        guard let lowerText = group(1), let joiner = group(3), let upperText = group(4),
              let start = Range(match.range(at: 1), in: line)?.lowerBound, let end = Range(match.range(at: 4), in: line)?.lowerBound else { return line }
        let lowerUnit = group(2).map(canonical), upperUnit = group(5).map(canonical)
        // "1 cup or 125g" is one amount in two measures.
        guard lowerUnit == nil || lowerUnit == upperUnit else { return line }
        let lower = value(lowerText, unit: upperUnit), upper = value(upperText, unit: upperUnit)
        guard lower > 0, lower < upper, upper <= lower * 10 else { return line }
        // "4 - 6oz fillets", "2 - 7g sachets" and "3 - 25g chocolate bars" are a count and a size; "100 - 150g" and "1 - 1½ lb" are ranges.
        let isSpacedDash = joiner.first?.isWhitespace == true && joiner.contains(where: "-–—".contains)
        if isSpacedDash, let upperUnit, lowerUnit == nil, lower == lower.rounded(), upper == upper.rounded(),
           ["oz", "lbs"].contains(upperUnit) || (["g", "ml"].contains(upperUnit) && (upper > lower * 3 || namesPack(line[end...]))) { return line }
        return line.replacingCharacters(in: start..<end, with: "")
    }

    /// "7g sachets yeast" and "7g yeast sachets".
    private static func namesPack(_ text: Substring) -> Bool {
        text.range(of: #"\b"# + IngredientLineParser.packWords, options: [.regularExpression, .caseInsensitive]) != nil
    }

    private static func canonical(_ unit: String) -> String {
        let key = unit.lowercased().replacingOccurrences(of: #"\s+"#, with: " ", options: .regularExpression)
        return UnitConversion.unitSynonyms[key] ?? key
    }

    /// 1.5 for "1 and 1/2", "1-1/2" and "1,5"; 1500 for "1,500" of grams.
    private static func value(_ number: String, unit: String?) -> Double {
        IngredientLineParser.parseQuantity(IngredientLineParser.joiningThousands(number, unit: unit)
            .replacingOccurrences(of: ",", with: ".")
            .replacingOccurrences(of: #"\s+(?:(?:and|&)\s+)?|-"#, with: " ", options: [.regularExpression, .caseInsensitive]))
    }

    // MARK: - Patterns

    private static let openingRegex = regex(before: "^", dash: #"\s*[-–—]\s*"#, unit: { "(?:" + $0 + ")?" })
    /// After the food a spaced dash is punctuation ("Flour type 55 - 200g"), and "00-500g" and "Type 405-500g" are kinds of flour.
    private static let measuredRegex = regex(before: #"(?<![\p{L}\d.,/-])(?<!\btype?\s)(?!0+(?![.,/\d]))"#, dash: "[-–—]", unit: { $0 })

    /// Groups: the lower number, its unit, what joins them, the upper number, its unit.
    private static func regex(before: String, dash: String, unit: (String) -> String) -> NSRegularExpression? {
        let number = #"(\d{1,2}(?:\s+(?:(?:and|&)\s+)?|-)\d+/\d+|\d+/\d+|\d+(?:[.,]\d+)?)"#
        let spellings = UnitConversion.unitSynonyms.keys.sorted { $0.count != $1.count ? $0.count > $1.count : $0 < $1 }
            .map(NSRegularExpression.escapedPattern).joined(separator: "|")
        let measure = #"\s*("# + spellings + #")\b\.?(?!\p{L})"#
        // "To" and "or" in the languages an import reads.
        let joiner = "(" + dash + #"|\s+(?:to|or|bis|oder|ou|à|a|o)\s+)"#
        let size = #"(?:inch(?:es)?\b|in\b|["”″]|[cm]ms?\b|(?:centi|milli)met)"#
        // The number ends here, and isn't a size, a percentage or a pack: "4 or 6 inch tortillas", "1 or 2% milk", "2 - 8-ounce packages".
        let ends = #"(?!\d|[.,;:/]|\s*[-–—]\s*\d|[-–—]\p{L}|\s+(?:and|&)\s+\d+/\d|\s+(?!"# + IngredientLineParser.packSizePattern + #")\d|\s*%|\s*per ?cent\b|\s*"# + size
            + #"|\s*[x×]\s*[\d./]+[\s-]*"# + size + ")"
        return try? NSRegularExpression(pattern: before + number + "(?:" + measure + ")?" + joiner + number + ends + unit(measure),
                                        options: .caseInsensitive)
    }
}
